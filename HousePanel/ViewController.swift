import UIKit
import WebKit

final class ViewController: UIViewController {
    private let cfgKey = "ha-panel.cfg.v1"
    private let defaultBase = "http://192.168.0.23"
    private let panelPath = "/local/panel/index.html"
    private var webView: WKWebView!
    private var syncTimer: Timer?
    private var lastToken = ""
    private var lastBase = ""
    private var observedToken = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.039, green: 0.051, blue: 0.071, alpha: 1)

        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        webView = WKWebView(frame: view.bounds, configuration: configuration)
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(webView)

        loadInitial()
        syncTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            self?.syncFromWeb()
        }
        if let timer = syncTimer {
            RunLoop.main.add(timer, forMode: .common)
        }
    }

    private func normalizedBase(_ value: String) -> String {
        var s = value.trimmingCharacters(in: .whitespacesAndNewlines)
        while s.hasSuffix("/") {
            s.removeLast()
        }
        return s.isEmpty ? defaultBase : s
    }

    private func loadInitial() {
        let token = (KeychainStore.load("token") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let base = normalizedBase(KeychainStore.load("base") ?? defaultBase)
        lastToken = token
        lastBase = base
        loadPanel(token: token, base: base)
    }

    private func loadPanel(token: String, base: String) {
        let b = normalizedBase(base)
        var urlString = b + panelPath
        if !token.isEmpty,
           let encodedBase = b.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
           let encodedToken = token.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
            urlString += "#url=" + encodedBase + "&token=" + encodedToken
        }
        if let url = URL(string: urlString) {
            webView.load(URLRequest(url: url))
        }
    }

    private func syncFromWeb() {
        webView.evaluateJavaScript("localStorage.getItem('\(cfgKey)')") { [weak self] result, _ in
            guard let self = self else { return }
            var obj: [String: Any]?
            if let raw = result as? String,
               let data = raw.data(using: .utf8),
               let json = try? JSONSerialization.jsonObject(with: data, options: []),
               let dict = json as? [String: Any] {
                obj = dict
            }

            if let token = obj?["token"] as? String,
               !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let cleanToken = token.trimmingCharacters(in: .whitespacesAndNewlines)
                self.observedToken = true
                if cleanToken != self.lastToken {
                    self.lastToken = cleanToken
                    KeychainStore.save(cleanToken, account: "token")
                }
                if let base = obj?["base"] as? String, !base.isEmpty {
                    let cleanBase = self.normalizedBase(base)
                    if cleanBase != self.lastBase {
                        self.lastBase = cleanBase
                        KeychainStore.save(cleanBase, account: "base")
                    }
                }
            } else if self.observedToken {
                // The web panel cleared its saved token and settings.
                self.observedToken = false
                self.lastToken = ""
                KeychainStore.delete("token")
                KeychainStore.delete("base")
            }
        }
    }
}
