// swiftc -parse-as-library native/ProxyProfile.swift tests/profiles.swift -o .work/profiles
import Foundation
@main struct ProfileTests {
    static func main() throws {
        let http = try ProxyProfile.parse("[app]\nlisten-addr = \"127.0.0.1:8080\" # local\n[desync.tls]\ndisorder = true")
        precondition(http.mode == .http && http.port == 8080)
        let socks = try ProxyProfile.parse("\u{FEFF}[app]\r\nmode='socks5'\r\nlisten-addr='127.0.0.1:1080'\r\nauto-configure-network = false")
        precondition(socks.mode == .socks5 && socks.port == 1080)
        for part in ["", "listen-addr=\"127.0.0.1:0\"", "listen-addr='0.0.0.0:7777'",
                     "listen-addr='127.0.0.1:65536'", "listen-addr='127.0.0.1:22'",
                     "listen-addr='example.com:8888'", "listen-addr='127.0.0.1:8080; echo hello'",
                     "listen-addr='127.0.0.1:8080'\nmode='tun'", "listen-addr='127.0.0.1:8080'\nmode='socks'",
                     "listen-addr='127.0.0.1:8888'\nauto-configure-network=true",
                     "listen-addr='127.0.0.1:8888'\nlisten-addr='127.0.0.1:8888'",
                     "[app]\nlisten-addr='127.0.0.1:8080'", "[other]\nlisten-addr='127.0.0.1:8080'"] {
            precondition((try? ProxyProfile.parse("[app]\n" + part)) == nil, part)
        }
        print("PASS local profile import, HTTP/SOCKS5, bad, duplicate, system and external endpoints")
    }
}
