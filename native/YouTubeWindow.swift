import SwiftUI
import Network
import WebKit

/// Only manually opened windows use this controller. The companion launcher
/// uses the same YouTubeWindow as its sole application scene.
@MainActor
final class PlayerWindowController: NSObject, ObservableObject, NSWindowDelegate {
    private var window: NSWindow?
    private var current: ProxyProfile?

    func show(_ profile: ProxyProfile?) {
        if let window, current == profile {
            window.makeKeyAndOrderFront(nil)
            return
        }
        let next = NSWindow(contentViewController: NSHostingController(rootView: YouTubeWindow(profile: profile)))
        next.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        next.title = "YouTube · Tube2015"
        next.isReleasedWhenClosed = false
        next.delegate = self
        next.setContentSize(NSSize(width: 1280, height: 800))
        next.center()
        next.setFrame(next.constrainFrameRect(next.frame, to: next.screen), display: false)
        let previous = window
        window = next
        current = profile
        next.makeKeyAndOrderFront(nil)
        previous?.close()
    }

    func windowWillClose(_ notification: Notification) {
        if let closing = notification.object as? NSWindow, closing === window {
            window = nil
            current = nil
        }
    }
}

private enum YouTubeRoute {
    static let home = URL(string: "https://www.youtube.com/")!
    static let domains = ["youtube.com", "googlevideo.com", "ytimg.com", "youtubei.googleapis.com",
                          "youtube.googleapis.com", "yt3.ggpht.com", "yt3.googleusercontent.com"]

    static func isPage(_ url: URL) -> Bool {
        guard url.scheme == "https", url.user == nil, url.password == nil,
              url.port == nil || url.port == 443, let host = url.host?.lowercased() else { return false }
        // Consent may be required before the first visit in a private data store.
        return ["youtube.com", "www.youtube.com", "consent.youtube.com"].contains(host)
    }

    static func store(for profile: ProxyProfile?) -> WKWebsiteDataStore {
        let store = WKWebsiteDataStore.nonPersistent()
        if let profile {
            let endpoint = NWEndpoint.hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: profile.port)!)
            var proxy: ProxyConfiguration
            switch profile.mode {
            case .http: proxy = ProxyConfiguration(httpCONNECTProxy: endpoint, tlsOptions: nil)
            case .socks5: proxy = ProxyConfiguration(socksv5Proxy: endpoint)
            }
            proxy.matchDomains = domains
            proxy.allowFailover = false
            store.proxyConfigurations = [proxy]
        }
        return store
    }
}

private extension WKScriptMessage {
    var fromYouTube: Bool {
        let origin = frameInfo.securityOrigin
        return frameInfo.isMainFrame && origin.protocol == "https" &&
               (origin.port == 0 || origin.port == 443) &&
               ["youtube.com", "www.youtube.com"].contains(origin.host)
    }
}

// The only external links this isolated world opens are the two Telegram
// destinations and the source attribution next to the rating.
private final class BannerClick: NSObject, WKScriptMessageHandler {
    static let source = """
        document.addEventListener("click", event => {
            if (!event.isTrusted || event.button !== 0) return;
            const link = event.target?.closest?.("#tube2015-samovar a[href], a#tube2015-samovar-shortcut[href], a#tube2015-rating[href]");
            if (!link) return;
            if ((link.id === "tube2015-rating") !== (link.href === "https://returnyoutubedislike.com/")) return;
            event.preventDefault();
            event.stopImmediatePropagation();
            window.webkit.messageHandlers.tube2015Telegram.postMessage(link.href);
        }, true);
        """

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.fromYouTube, let address = message.body as? String,
              ["https://t.me/samovarvpn_bot", "https://t.me/samovarvpn_official",
               "https://returnyoutubedislike.com/"].contains(address),
              let url = URL(string: address) else { return }
        NSWorkspace.shared.open(url)
    }
}

private final class BlockRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest) async -> URLRequest? { nil }
}

// Accept an ID only. Never forward a page URL, headers, cookies or credentials.
private final class VideoVotes: NSObject, WKScriptMessageHandlerWithReply {
    private let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        config.urlCredentialStorage = nil
        config.timeoutIntervalForRequest = 6
        config.timeoutIntervalForResource = 8
        return URLSession(configuration: config, delegate: BlockRedirects(), delegateQueue: nil)
    }()

    deinit { session.invalidateAndCancel() }

    func userContentController(_ controller: WKUserContentController,
                               didReceive message: WKScriptMessage) async -> (Any?, String?) {
        guard message.fromYouTube, let id = message.body as? String, id.utf8.count == 11,
              id.range(of: "^[A-Za-z0-9_-]{11}$", options: .regularExpression) != nil,
              let url = URL(string: "https://returnyoutubedislikeapi.com/votes?videoId=\(id)")
        else { return (nil, "Invalid video request") }
        do {
            let (stream, response) = try await session.bytes(from: url)
            defer { stream.task.cancel() }
            guard let http = response as? HTTPURLResponse, http.url == url else {
                return (nil, "Invalid response")
            }
            var data = Data()
            for try await byte in stream {
                guard data.count < 65_536 else { return (nil, "Response too large") }
                data.append(byte)
            }
            return (["status": http.statusCode, "responseText": String(decoding: data, as: UTF8.self)], nil)
        } catch {
            return (nil, "Votes unavailable")
        }
    }
}

@MainActor
private final class Playback: NSObject, ObservableObject, WKNavigationDelegate {
    let view: WKWebView?
    let profile: ProxyProfile?
    private var observations = [NSKeyValueObservation]()
    private var destination = YouTubeRoute.home
    @Published var error: String?
    @Published var notice: String?
    @Published var loading = false
    @Published var back = false
    @Published var forward = false

    init(profile: ProxyProfile?) {
        self.profile = profile
        guard let path = Bundle.main.url(forResource: "Tube2015.user", withExtension: "js"),
              let source = try? String(contentsOf: path, encoding: .utf8), !source.isEmpty else {
            view = nil
            super.init()
            error = "В приложении нет скрипта Tube2015. Проверьте сборку."
            return
        }
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = YouTubeRoute.store(for: profile)
        configuration.preferences.isElementFullscreenEnabled = true
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        let world = WKContentWorld.world(name: "local.tube2015.player")
        let scripts = configuration.userContentController
        scripts.add(BannerClick(), contentWorld: world, name: "tube2015Telegram")
        scripts.addScriptMessageHandler(VideoVotes(), contentWorld: world, name: "tube2015Votes")
        for script in [BannerClick.source, source] {
            scripts.addUserScript(WKUserScript(source: script, injectionTime: .atDocumentStart,
                                               forMainFrameOnly: true, in: world))
        }
        let browser = WKWebView(frame: .zero, configuration: configuration)
        view = browser
        super.init()
        browser.navigationDelegate = self
        browser.allowsBackForwardNavigationGestures = true
        // History can change without a page load when YouTube navigates in-place.
        observations = [\WKWebView.canGoBack, \WKWebView.canGoForward, \WKWebView.isLoading].map { key in
            browser.observe(key, options: [.new]) { [weak self] _, _ in
                DispatchQueue.main.async {
                    guard let self, let view = self.view else { return }
                    self.back = view.canGoBack
                    self.forward = view.canGoForward
                    self.loading = view.isLoading
                }
            }
        }
    }

    func go(_ url: URL) {
        guard YouTubeRoute.isPage(url) else { return }
        destination = url
        error = nil
        notice = nil
        view?.load(URLRequest(url: url))
    }

    func reload() {
        if error != nil || view?.url == nil { go(destination) }
        else { view?.reload() }
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url else { decisionHandler(.cancel); return }
        if let frame = action.targetFrame, !frame.isMainFrame {
            // Preserve YouTube's normal HTTPS subframes. No custom URL schemes.
            decisionHandler(["https", "about", "blob", "data"].contains(url.scheme ?? "") ? .allow : .cancel)
            return
        }
        guard YouTubeRoute.isPage(url) else {
            decisionHandler(.cancel)
            if action.sourceFrame.isMainFrame {
                notice = "В этом окне можно открывать только страницы YouTube. Для других сайтов используйте Safari."
            }
            return
        }
        if action.targetFrame == nil {
            decisionHandler(.cancel)
            if action.navigationType == .linkActivated, action.sourceFrame.isMainFrame { go(url) }
            return
        }
        destination = url
        error = nil
        notice = nil
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        guard response.isForMainFrame else { decisionHandler(.allow); return }
        guard let url = response.response.url, YouTubeRoute.isPage(url), response.canShowMIMEType else {
            decisionHandler(.cancel)
            notice = "Этот переход недоступен в окне YouTube."
            return
        }
        if let http = response.response as? HTTPURLResponse, http.statusCode >= 400 {
            notice = "Не удалось получить страницу YouTube. Код HTTP \(http.statusCode)."
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        failed(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        failed(error)
    }

    private func failed(_ cause: Error) {
        let failure = cause as NSError
        guard !(failure.domain == NSURLErrorDomain && failure.code == NSURLErrorCancelled) else { return }
        var detail = "Проверьте подключение к интернету."
        if let profile {
            detail = "Проверьте, что локальный прокси запущен на 127.0.0.1:\(profile.port) и выбран правильный протокол."
        }
        error = "\(detail) \(failure.localizedDescription)"
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        error = "WebKit завершил работу страницы. Нажмите «Повторить», чтобы открыть её заново."
    }
}

private struct PlayerView: NSViewRepresentable {
    let browser: WKWebView
    func makeNSView(context: Context) -> WKWebView { browser }
    func updateNSView(_ view: WKWebView, context: Context) {}
    static func dismantleNSView(_ view: WKWebView, coordinator: ()) {
        view.navigationDelegate = nil
        view.stopLoading()
        view.pauseAllMediaPlayback()
    }
}

@MainActor
struct YouTubeWindow: View {
    @StateObject private var session: Playback

    init(profile: ProxyProfile?) {
        _session = StateObject(wrappedValue: Playback(profile: profile))
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button("Назад", systemImage: "chevron.backward") { session.view?.goBack() }
                    .keyboardShortcut("[").disabled(!session.back).help("Назад")
                Button("Вперёд", systemImage: "chevron.forward") { session.view?.goForward() }
                    .keyboardShortcut("]").disabled(!session.forward).help("Вперёд")
                Button("Обновить", systemImage: "arrow.clockwise") { session.reload() }
                    .keyboardShortcut("r").help("Обновить")
                Button("На главную", systemImage: "house") { session.go(YouTubeRoute.home) }
                    .help("На главную YouTube")
                Spacer()
                if session.loading { ProgressView().controlSize(.small) }
                if let profile = session.profile {
                    let name = profile.mode == .http ? "HTTP CONNECT" : "SOCKS5"
                    Text("\(name) · 127.0.0.1:\(String(profile.port))")
                        .font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                } else {
                    Text("Приватное окно").font(.callout).foregroundStyle(.secondary)
                }
            }
            .labelStyle(.iconOnly).buttonStyle(.borderless).padding(.horizontal, 16).padding(.vertical, 10)
            Divider()
            if let notice = session.notice {
                HStack {
                    Text(notice)
                    Spacer()
                    Button("Закрыть", systemImage: "xmark") { session.notice = nil }
                        .labelStyle(.iconOnly).buttonStyle(.borderless)
                }.padding(12).background(.yellow.opacity(0.15))
            }
            ZStack {
                if let view = session.view {
                    PlayerView(browser: view)
                        .onAppear { if view.url == nil { session.go(YouTubeRoute.home) } }
                }
                if let error = session.error {
                    ContentUnavailableView {
                        Label("Не удалось открыть YouTube", systemImage: "exclamationmark.triangle")
                    } description: {
                        Text(error).frame(maxWidth: 460)
                    } actions: {
                        if session.view != nil {
                            Button("Повторить") { session.reload() }.buttonStyle(.borderedProminent)
                        }
                    }.frame(maxWidth: .infinity, maxHeight: .infinity).background(.background)
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        }.frame(minWidth: 700, minHeight: 500)
    }
}
