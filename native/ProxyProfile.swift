import Foundation

/// A connection to an already running local instance, never a system proxy.
/// Only the address and transport from SpoofDPI's [app] table are imported.
/// No shell expansion, remote URLs, credentials or packet rules are evaluated.
struct ProxyProfile: Equatable {
    enum Mode: String, CaseIterable { case http, socks5 }
    let mode: Mode
    let port: UInt16

    enum Problem: String, LocalizedError {
        case invalid = "Проверьте синтаксис раздела [app] в файле SpoofDPI."
        case missing = "Укажите listen-addr в разделе [app], например \"127.0.0.1:8080\"."
        case network = "Нужен локальный профиль без перенастройки системной сети."
        case mode = "Поддерживаются только локальные режимы http и socks5."
        case address = "Допустим адрес 127.0.0.1 и порт от 1024 до 65535."
        var errorDescription: String? { rawValue }
    }

    init(mode: Mode, port: UInt16) throws {
        guard port >= 1024 else { throw Problem.address }
        self.mode = mode
        self.port = port
    }

    static func parse(_ text: String) throws -> ProxyProfile {
        guard text.utf8.count <= 262144, !text.contains("\0"),
              !text.contains("\"\"\""), !text.contains("'''") else { throw Problem.invalid }
        var inApp = false, seen = false
        var values = [String:String]()
        let source = text.dropFirst(text.first == "\u{FEFF}" ? 1 : 0)
        for line in source.split(whereSeparator: { $0.isNewline }) {
            // Accepted fields have no escapes or literal '#' characters.
            let part = line.prefix { $0 != "#" }.trimmingCharacters(in: .whitespaces)
            if part.isEmpty { continue }
            if part.hasPrefix("[") {
                guard part.hasSuffix("]") else { throw Problem.invalid }
                inApp = part.dropFirst().dropLast().trimmingCharacters(in: .whitespaces) == "app"
                if inApp {
                    guard !seen else { throw Problem.invalid }
                    seen = true
                }
                continue
            }
            guard inApp else { continue }
            let pair = part.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
                .map { $0.trimmingCharacters(in: .whitespaces) }
            guard pair.count == 2, !pair[0].isEmpty, !pair[1].isEmpty,
                  pair[0].allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }),
                  values[pair[0]] == nil else { throw Problem.invalid }
            values[pair[0]] = pair[1]
        }
        func quoted(_ key: String) throws -> String? {
            guard let s = values[key] else { return nil }
            guard s.count >= 2, let q = s.first, (q == "\"" || q == "'"), s.last == q else { throw Problem.invalid }
            return String(s.dropFirst().dropLast())
        }
        guard (values["auto-configure-network"] ?? "false") == "false" else { throw Problem.network }
        guard let mode = Mode(rawValue: try quoted("mode") ?? "http") else { throw Problem.mode }
        guard let address = try quoted("listen-addr") else { throw Problem.missing }
        let parts = address.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2, parts[0] == "127.0.0.1", let port = UInt16(parts[1]),
              String(port) == parts[1] else { throw Problem.address }
        return try ProxyProfile(mode: mode, port: port)
    }
}
