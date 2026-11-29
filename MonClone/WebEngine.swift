import Foundation
import WebKit
import Network
import UIKit

/// Holds one live WKWebView bound to one profile.
/// The web view is created once per profile and kept alive while switching,
/// so switching compartments never reloads or loses the session state.
final class ProfileWebView: NSObject, ObservableObject {
    let profile: Profile
    let webView: WKWebView

    @Published var progress: Double = 0
    @Published var isLoading: Bool = false
    @Published var canGoBack: Bool = false
    @Published var canGoForward: Bool = false

    private var progressObservation: NSKeyValueObservation?
    private var loadingObservation: NSKeyValueObservation?
    private var backObservation: NSKeyValueObservation?
    private var forwardObservation: NSKeyValueObservation?

    init(profile: Profile) {
        self.profile = profile

        let store = WKWebsiteDataStore(forIdentifier: profile.id)
        if profile.hasProxy, let proxy = Self.makeProxy(for: profile) {
            // Per-profile route: only this compartment's traffic uses the proxy.
            store.proxyConfigurations = [proxy]
        }

        let config = WKWebViewConfiguration()
        config.websiteDataStore = store
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

        let wv = WKWebView(frame: .zero, configuration: config)
        // Present as mobile Safari so muse.ai serves its web-app UI.
        wv.customUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1 MonClone/1.0"
        wv.allowsBackForwardNavigationGestures = true
        self.webView = wv

        super.init()

        wv.navigationDelegate = self
        wv.uiDelegate = self

        progressObservation = wv.observe(\.estimatedProgress, options: [.new]) { [weak self] wv, _ in
            DispatchQueue.main.async { self?.progress = wv.estimatedProgress }
        }
        loadingObservation = wv.observe(\.isLoading, options: [.new]) { [weak self] wv, _ in
            DispatchQueue.main.async { self?.isLoading = wv.isLoading }
        }
        backObservation = wv.observe(\.canGoBack, options: [.new]) { [weak self] wv, _ in
            DispatchQueue.main.async { self?.canGoBack = wv.canGoBack }
        }
        forwardObservation = wv.observe(\.canGoForward, options: [.new]) { [weak self] wv, _ in
            DispatchQueue.main.async { self?.canGoForward = wv.canGoForward }
        }

        if let url = URL(string: profile.startURL) {
            wv.load(URLRequest(url: url))
        }
    }

    private static func makeProxy(for profile: Profile) -> ProxyConfiguration? {
        guard (1...65535).contains(profile.proxyPort),
              let port = NWEndpoint.Port(rawValue: UInt16(profile.proxyPort)) else { return nil }
        let endpoint = NWEndpoint.hostPort(host: NWEndpoint.Host(profile.proxyHost), port: port)
        let proxy: ProxyConfiguration
        switch profile.proxyKind {
        case .http:
            proxy = ProxyConfiguration(httpCONNECTProxy: endpoint, tlsOptions: nil)
        case .socks5:
            proxy = ProxyConfiguration(socksv5Proxy: endpoint)
        case .none:
            return nil
        }
        if !profile.proxyUser.isEmpty {
            proxy.applyCredential(username: profile.proxyUser, password: profile.proxyPass)
        }
        return proxy
    }

    func loadHome() {
        if let url = URL(string: profile.startURL) {
            webView.load(URLRequest(url: url))
        }
    }

    func checkIP() {
        if let url = URL(string: "https://ipinfo.io/what-is-my-ip") {
            webView.load(URLRequest(url: url))
        }
    }

    func clearData(completion: @escaping () -> Void) {
        let store = webView.configuration.websiteDataStore
        store.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(),
                         modifiedSince: Date(timeIntervalSince1970: 0)) {
            DispatchQueue.main.async { completion() }
        }
    }
}

extension ProfileWebView: WKNavigationDelegate, WKUIDelegate {
    // Popups / target=_blank (OAuth windows) load inside the same compartment
    // so the login flow keeps this profile's cookies and proxy route.
    func webView(_ webView: WKWebView,
                 createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = navigationAction.request.url {
            webView.load(URLRequest(url: url))
        }
        return nil
    }

    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if let url = navigationAction.request.url,
           let scheme = url.scheme?.lowercased(),
           !["http", "https", "about", "blob", "data"].contains(scheme) {
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }
}

/// Cache of live compartment web views.
final class WebViewCache: ObservableObject {
    @Published private(set) var holders: [UUID: ProfileWebView] = [:]

    func holder(for profile: Profile) -> ProfileWebView {
        if let existing = holders[profile.id] {
            return existing
        }
        let created = ProfileWebView(profile: profile)
        holders[profile.id] = created
        return created
    }

    func evict(profileID: UUID) {
        holders[profileID]?.webView.stopLoading()
        holders[profileID] = nil
    }
}
