import SwiftUI
import SafariServices
import UniformTypeIdentifiers

// The companion launcher owns the local process. Invalid arguments must never
// silently open an unproxied window.
private enum Launch {
    static let proxy: ProxyProfile? = {
        let args = CommandLine.arguments
        guard args.dropFirst().contains(where: { $0.hasPrefix("--tube2015-") }) else { return nil }
        guard args.count == 3, args[1] == "--tube2015-local-port",
              let profile = validatedProfile(mode: .http, port: args[2]) else {
            fputs("Expected --tube2015-local-port followed by a port from 1024 to 65535.\n", stderr)
            exit(64)
        }
        return profile
    }()
}

private func validatedProfile(mode: ProxyProfile.Mode, port: String) -> ProxyProfile? {
    guard (1...5).contains(port.utf8.count), port.utf8.allSatisfy({ (48...57).contains($0) }),
          let value = UInt16(port), value >= 1024 else { return nil }
    return try? ProxyProfile(mode: mode, port: value)
}

private final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool {
        // This also tells a waiting launcher to shut its helper down.
        true
    }
}

@main
struct Tube2015App: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var player = PlayerWindowController()

    var body: some Scene {
        Window(Launch.proxy == nil ? "Tube2015" : "YouTube · Tube2015", id: "main") {
            if let proxy = Launch.proxy {
                YouTubeWindow(profile: proxy)
            } else {
                SettingsView(openPlayer: player.show)
            }
        }
        .defaultSize(width: Launch.proxy == nil ? 510 : 1280, height: Launch.proxy == nil ? 410 : 800)
        .windowResizability(Launch.proxy == nil ? .contentSize : .contentMinSize)
    }
}

private final class Status: ObservableObject {
    @Published var safari = false
    @Published var active = false
    @Published var needsHelp = false
}

private struct SettingsView: View {
    let openPlayer: (ProxyProfile?) -> Void
    private let extensionID = "local.tube2015.Safari.Extension"
    @Environment(\.scenePhase) private var phase
    @StateObject private var status = Status()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable().frame(width: 64, height: 64)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Tube2015").font(.largeTitle.bold())
                    if status.safari {
                        Label(status.active ? "Расширение включено" : "Локальная сборка для Safari",
                              systemImage: status.active ? "checkmark.circle.fill" : "safari")
                            .foregroundStyle(status.active ? Color.green : .secondary)
                    } else {
                        Text("YouTube в стиле декабря 2015 года").foregroundStyle(.secondary)
                    }
                }
            }
            Picker("Режим", selection: $status.safari) {
                Text("Отдельное окно YouTube").tag(false)
                Text("Расширение Safari").tag(true)
            }.pickerStyle(.segmented).labelsHidden()
            if status.safari {
                safariSettings
            } else {
                PlayerSettings(open: openPlayer)
            }
        }
        .frame(width: 462, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .padding(24)
        .onAppear { update() }
        .onChange(of: phase) { _, newPhase in if newPhase == .active { update() } }
    }

    @ViewBuilder private var safariSettings: some View {
        Text("Если тема уже работает через Userscripts, закройте это окно. Два варианта одновременно включать не нужно.")
            .fixedSize(horizontal: false, vertical: true)
        if status.active {
            Text("Разрешите Tube2015 доступ только к youtube.com. Для переключения темы нажмите значок перемотки в панели Safari.")
        } else {
            Text("Это сборка без сертификата Apple. Для проверки откройте «Safari → Настройки → Дополнения» и включите функции для веб-разработчиков. Во вкладке «Разработчик» разрешите неподписанные расширения.")
            Text("В разделе «Расширения» включите Tube2015 и дайте доступ только к youtube.com. Разрешение на неподписанные расширения сбрасывается при полном выходе из Safari.")
        }
        if status.needsHelp {
            Text("Откройте Safari и нажмите ⌘, для перехода к настройкам вручную.").foregroundStyle(.secondary)
        }
        HStack {
            Spacer()
            Button("Закрыть") { NSApp.keyWindow?.performClose(nil) }.keyboardShortcut(.cancelAction)
            Button("Расширения Safari…") {
                SFSafariApplication.showPreferencesForExtension(withIdentifier: extensionID) { error in
                    DispatchQueue.main.async { status.needsHelp = error != nil }
                }
            }
        }
    }

    private func update() {
        SFSafariExtensionManager.getStateOfSafariExtension(withIdentifier: extensionID) { state, _ in
            DispatchQueue.main.async { status.active = state?.isEnabled ?? false }
        }
    }
}

private final class PlayerOptions: ObservableObject {
    @Published var useProxy = false
    @Published var mode = ProxyProfile.Mode.http
    @Published var port = "8080"
    @Published var importing = false
    @Published var importError: String?
}

private struct PlayerSettings: View {
    let open: (ProxyProfile?) -> Void
    @StateObject private var settings = PlayerOptions()

    private var profile: ProxyProfile? { validatedProfile(mode: settings.mode, port: settings.port) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Тема и баннер SamovarVPN уже встроены. Окно работает отдельно от Safari и не меняет настройки сети на Mac.")
                .fixedSize(horizontal: false, vertical: true)
            GroupBox {
                VStack(alignment: .leading, spacing: 12) {
                    Toggle("Локальный прокси SpoofDPI", isOn: $settings.useProxy)
                        .toggleStyle(.switch).font(.headline)
                    HStack {
                        Picker("Протокол", selection: $settings.mode) {
                            Text("HTTP CONNECT").tag(ProxyProfile.Mode.http)
                            Text("SOCKS5").tag(ProxyProfile.Mode.socks5)
                        }.labelsHidden().frame(width: 155)
                        Spacer()
                        Text("127.0.0.1").monospacedDigit().foregroundStyle(.secondary)
                        TextField("Порт", text: $settings.port).textFieldStyle(.roundedBorder)
                            .frame(width: 78).accessibilityLabel("Порт прокси")
                    }.disabled(!settings.useProxy)
                    HStack(spacing: 12) {
                        Button("Импорт TOML…") { settings.importing = true }
                        Text("Из файла читаются только параметры подключения. Запустите прокси отдельно.")
                            .font(.callout).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let error = settings.importError {
                        HStack {
                            Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.red)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer()
                            Button("Закрыть сообщение", systemImage: "xmark") { settings.importError = nil }
                                .labelStyle(.iconOnly).buttonStyle(.borderless)
                        }
                    } else if settings.useProxy && profile == nil {
                        Text("Введите порт от 1024 до 65535.").foregroundStyle(.red)
                    }
                }.padding(8)
            }
            HStack {
                Label("Приватный сеанс", systemImage: "lock")
                    .font(.callout).foregroundStyle(.secondary)
                Spacer()
                Button(settings.useProxy ? "Открыть YouTube через прокси" : "Открыть YouTube") {
                    if !settings.useProxy { open(nil) }
                    else if let profile { open(profile) }
                }
                .disabled(settings.importError != nil || (settings.useProxy && profile == nil))
                .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
            }
        }
        .fileImporter(isPresented: $settings.importing, allowedContentTypes: [UTType(filenameExtension: "toml") ?? .plainText]) { result in
            do {
                let url = try result.get()
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                let limit = 256 * 1024
                guard url.isFileURL, try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
                    throw CocoaError(.fileReadUnsupportedScheme)
                }
                let file = try FileHandle(forReadingFrom: url)
                defer { try? file.close() }
                guard let data = try file.read(upToCount: limit + 1), data.count <= limit,
                      let text = String(data: data, encoding: .utf8) else {
                    settings.importError = "Выберите непустой файл TOML в UTF-8 размером до 256 КБ."
                    return
                }
                let imported = try ProxyProfile.parse(text)
                settings.mode = imported.mode
                settings.port = String(imported.port)
                settings.useProxy = true
                settings.importError = nil
            } catch {
                settings.importError = "Не удалось импортировать профиль. " + error.localizedDescription
            }
        }
        .onChange(of: settings.port) { _, _ in settings.importError = nil }
        .onChange(of: settings.mode) { _, _ in settings.importError = nil }
        .onChange(of: settings.useProxy) { _, _ in settings.importError = nil }
    }
}
