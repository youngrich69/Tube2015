import SwiftUI
import SafariServices

@main
struct Tube2015App: App {
    var body: some Scene {
        Window("Tube2015", id: "main") {
            SettingsView()
        }.windowResizability(.contentSize)
    }
}

private final class Status: ObservableObject {
    @Published var active = false
    @Published var needsHelp = false
}

private struct SettingsView: View {
    private let extensionID = "local.tube2015.Safari.Extension"
    @Environment(\.scenePhase) private var phase
    @StateObject private var status = Status()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable().frame(width: 72, height: 72)
                VStack(alignment: .leading, spacing: 5) {
                    Text("Tube2015").font(.largeTitle.bold())
                    Label(status.active ? "Расширение включено" : "Локальная сборка для Safari",
                          systemImage: status.active ? "checkmark.circle.fill" : "safari")
                    .foregroundStyle(status.active ? Color.green : .secondary)
                }
            }
            Divider()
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
                Button("Закрыть") { NSApplication.shared.terminate(nil) }.keyboardShortcut(.cancelAction)
                Button("Расширения Safari…") {
                    SFSafariApplication.showPreferencesForExtension(withIdentifier: extensionID) { error in
                        DispatchQueue.main.async { status.needsHelp = error != nil }
                    }
                }
            }
        }
        .frame(width: 430, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .padding(24)
        .onAppear { update() }
        .onChange(of: phase) { _, newPhase in if newPhase == .active { update() } }
    }

    private func update() {
        SFSafariExtensionManager.getStateOfSafariExtension(withIdentifier: extensionID) { state, _ in
            DispatchQueue.main.async { status.active = state?.isEnabled ?? false }
        }
    }
}
