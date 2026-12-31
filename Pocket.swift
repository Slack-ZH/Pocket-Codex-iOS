import SwiftUI
import Security
import WebKit
import VisionKit
import Vision
import Network
import AVFoundation

struct Pair: Codable {
    let host: String
    var secret: String
    var url: URL { URL(string: "https://\(host)/")! }
    static func valid(_ value: String) -> Bool {
        value.utf8.count == 43 && value.range(of: #"^[A-Za-z0-9_-]{43}$"#, options: .regularExpression) != nil
    }
    init?(_ code: String) {
        guard code.utf8.count < 160, let parts = URLComponents(string: code),
              let host = parts.host, let secret = parts.fragment, Self.valid(secret),
              host.range(of: #"^[a-z0-9-]{1,63}\.trycloudflare\.com$"#, options: .regularExpression) != nil,
              code == "https://\(host)/#\(secret)" else { return nil }
        self.host = host
        self.secret = secret
    }
}

enum Vault {
    private static let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "PocketCodex.Direct.v2",
        kSecAttrAccount as String: "computer"
    ]
    static func read() -> Pair? {
        var q = query
        q[kSecReturnData as String] = true
        var item: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data, let p = try? JSONDecoder().decode(Pair.self, from: data)
        else { return nil }
        return Pair("https://\(p.host)/#\(p.secret)")
    }
    static func save(_ p: Pair) -> Bool {
        guard let bytes = try? JSONEncoder().encode(p) else { return false }
        let attrs: [String: Any] = [kSecValueData as String: bytes,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        let status = SecItemUpdate(query as CFDictionary, attrs as CFDictionary)
        if status != errSecItemNotFound { return status == errSecSuccess }
        return SecItemAdd(query.merging(attrs) { _, new in new } as CFDictionary, nil) == errSecSuccess
    }
    static func clear() -> Bool {
        let result = SecItemDelete(query as CFDictionary)
        return result == errSecSuccess || result == errSecItemNotFound
    }
}

@main struct PocketCodex: App {
    var body: some Scene { WindowGroup { MainView() } }
}

struct MainView: View {
    @State private var pair: Pair? = Vault.read()
    @State private var scanning = false
    @State private var confirm = false
    @State private var warning = ""
    @State private var generation = UUID()
    var body: some View {
        Group {
            if let pair {
                Client(pair: pair, reset: { self.pair = nil }, reload: {
                    self.pair = Vault.read() ?? pair
                    generation = UUID()
                }, rescan: { confirm = true }).id(generation)
            } else {
                VStack(spacing: 18) {
                    Image(systemName: "desktopcomputer").font(.system(size: 56)).foregroundStyle(.blue)
                    Text("Pocket Codex").font(.largeTitle.bold())
                    Text("打开电脑上的独立直连测试窗口，扫描自己的配对码。")
                        .foregroundStyle(.secondary).multilineTextAlignment(.center)
                    Button { scan() } label: {
                        Label("扫码连接电脑", systemImage: "qrcode.viewfinder").padding(8)
                    }.buttonStyle(.borderedProminent).controlSize(.large)
                    Text("对话和附件仅通过 P2P 直连传输。").font(.footnote).foregroundStyle(.secondary)
                }.padding(32)
            }
        }
        .sheet(isPresented: $scanning) {
            NavigationStack {
                Scanner { value in
                    scanning = false
                    if let value, let parsed = Pair(value) { pair = parsed }
                    else { warning = "请使用电脑独立测试窗口的二维码，并检查相机权限。" }
                }.navigationTitle("扫描电脑配对码").navigationBarTitleDisplayMode(.inline)
                    .toolbar { Button("取消") { scanning = false } }
            }
        }
        .confirmationDialog("清除手机上的配对信息？", isPresented: $confirm, titleVisibility: .visible) {
            Button("清除并重新扫码", role: .destructive) {
                guard Vault.clear() else { warning = "无法清除配对，请解锁手机后重试。"; return }
                pair = nil
            }
            Button("取消", role: .cancel) {}
        } message: { Text("如需撤销旧权限，请同时在电脑上点击「重新配对」。") }
        .alert("连接提示", isPresented: Binding(get: { !warning.isEmpty }, set: { if !$0 { warning = "" } })) {
            Button("好") { warning = "" }
        } message: { Text(warning) }
    }
    private func scan() {
        guard DataScannerViewController.isSupported else { warning = "这台设备不支持系统扫码。"; return }
        Task { @MainActor in
            if await AVCaptureDevice.requestAccess(for: .video), DataScannerViewController.isAvailable {
                scanning = true
            } else { warning = "请在系统设置中允许相机访问，并确认相机可用。" }
        }
    }
}

struct Scanner: UIViewControllerRepresentable {
    let result: (String?) -> Void
    func makeCoordinator() -> Handler { Handler(result) }
    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])],
            qualityLevel: .balanced, recognizesMultipleItems: false, isHighlightingEnabled: true)
        scanner.delegate = context.coordinator
        let handler = context.coordinator
        DispatchQueue.main.async {
            do { try scanner.startScanning() } catch { handler.finish(nil) }
        }
        return scanner
    }
    func updateUIViewController(_ view: DataScannerViewController, context: Context) {}
    static func dismantleUIViewController(_ view: DataScannerViewController, coordinator: Handler) {
        view.stopScanning()
        view.delegate = nil
    }
    final class Handler: NSObject, DataScannerViewControllerDelegate {
        var completion: ((String?) -> Void)?
        init(_ closure: @escaping (String?) -> Void) { completion = closure }
        func finish(_ value: String?) {
            let callback = completion
            completion = nil
            callback?(value)
        }
        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem],
                         allItems: [RecognizedItem]) {
            for case .barcode(let barcode) in addedItems {
                if let value = barcode.payloadStringValue { finish(value); return }
            }
        }
    }
}

struct Client: UIViewRepresentable {
    let pair: Pair
    let reset: () -> Void
    let reload: () -> Void
    let rescan: () -> Void
    func makeCoordinator() -> Handler { Handler(self) }
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.userContentController.addScriptMessageHandler(context.coordinator, contentWorld: .page, name: "pocketPair")
        let view = WKWebView(frame: .zero, configuration: config)
        view.navigationDelegate = context.coordinator
        view.uiDelegate = context.coordinator
        context.coordinator.show(view)
        return view
    }
    func updateUIView(_ view: WKWebView, context: Context) {}
    static func dismantleUIView(_ view: WKWebView, coordinator: Handler) {
        coordinator.monitor.cancel()
        view.configuration.userContentController.removeScriptMessageHandler(forName: "pocketPair", contentWorld: .page)
        view.stopLoading()
        view.navigationDelegate = nil
        view.uiDelegate = nil
    }
    @MainActor final class Handler: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandlerWithReply {
        let owner: Client
        var current: Pair
        let monitor = NWPathMonitor()
        var firstLoad = true
        init(_ owner: Client) { self.owner = owner; current = owner.pair }
        func show(_ view: WKWebView) {
            guard let url = Bundle.main.url(forResource: "Mobile", withExtension: "html"),
                  let data = try? Data(contentsOf: url) else {
                DispatchQueue.main.async { self.owner.reset() }
                return
            }
            // Simulate one HTTPS document with local bytes. Never navigate to the scanned website.
            let response = URLResponse(url: current.url, mimeType: "text/html", expectedContentLength: data.count, textEncodingName: "utf-8")
            view.loadSimulatedRequest(URLRequest(url: current.url), response: response, responseData: data)
            monitor.pathUpdateHandler = { [weak view] path in
                guard path.status == .satisfied else { return }
                DispatchQueue.main.async {
                    view?.evaluateJavaScript("window.dispatchEvent(new Event('pocket-path-change'))", completionHandler: nil)
                }
            }
            monitor.start(queue: DispatchQueue(label: "pocket.direct.path"))
        }
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            let allow = firstLoad && action.targetFrame?.isMainFrame == true && action.request.url == current.url && action.navigationType == .other
            firstLoad = false
            decisionHandler(allow ? .allow : .cancel)
        }
        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { owner.reload() }
        func userContentController(_ userContentController: WKUserContentController,
                                   didReceive message: WKScriptMessage, replyHandler: @escaping (Any?, String?) -> Void) {
            let origin = message.frameInfo.securityOrigin
            guard message.frameInfo.isMainFrame, origin.protocol == "https", origin.host == current.host,
                  message.webView?.url == current.url, let args = message.body as? [String: String] else {
                replyHandler(nil, "Invalid frame"); return
            }
            switch args["op"] {
            case "load": replyHandler(current.secret, nil)
            case "save":
                guard let key = args["secret"], Pair.valid(key) else { replyHandler(nil, "Invalid key"); return }
                current.secret = key
                if Vault.save(current) { replyHandler(true, nil) } else { replyHandler(nil, "Keychain unavailable") }
            case "forget":
                guard Vault.clear() else { replyHandler(nil, "Cannot remove pairing"); return }
                replyHandler(true, nil)
                owner.reset()
            case "reload": replyHandler(true, nil); owner.reload()
            case "rescan": replyHandler(true, nil); owner.rescan()
            default: replyHandler(nil, "Unknown request")
            }
        }
        func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                     initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
            guard var presenter = webView.window?.rootViewController else { completionHandler(false); return }
            while let next = presenter.presentedViewController { presenter = next }
            let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in completionHandler(false) })
            alert.addAction(UIAlertAction(title: "确认", style: .default) { _ in completionHandler(true) })
            presenter.present(alert, animated: true)
        }
    }
}
