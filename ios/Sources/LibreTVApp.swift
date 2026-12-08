import SwiftUI
import UIKit
import WebKit

private let lanURL = "http://192.168.8.174:8080/"
private let tunnelURL = "https://giants-opinion-titles-pointer.trycloudflare.com/"

@main
struct LibreTVApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

final class BrowserState: ObservableObject {
    @Published var isLoading = true
    @Published var errorText: String?
}

struct RootView: View {
    @AppStorage("serverURL") private var serverURL: String = lanURL
    @StateObject private var browser = BrowserState()
    @State private var draft: String = ""
    @State private var reloadToken = UUID()
    @State private var showingSettings = false

    var body: some View {
        ZStack {
            WebView(urlString: serverURL, reloadToken: reloadToken, state: browser)
                .ignoresSafeArea()

            VStack {
                HStack(spacing: 10) {
                    Spacer()
                    circleButton("arrow.clockwise") { reloadToken = UUID() }
                    circleButton("gearshape.fill") { openSettings() }
                }
                .padding(.top, 10)
                .padding(.trailing, 14)
                Spacer()
            }

            if let message = browser.errorText {
                errorCard(message)
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showingSettings) { settingsSheet }
    }

    private func circleButton(_ systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white)
                .padding(10)
                .background(Color.black.opacity(0.42), in: Circle())
        }
        .opacity(0.72)
    }

    private func errorCard(_ message: String) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 34, weight: .semibold))
                .foregroundColor(.orange)
            Text("打不开 LibreTV")
                .font(.headline)
            Text(message)
                .font(.footnote)
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
            Text(serverURL)
                .font(.caption2)
                .foregroundColor(.secondary)
            HStack(spacing: 12) {
                Button("重试") { reloadToken = UUID() }
                    .buttonStyle(.bordered)
                Button("换地址") { openSettings() }
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(22)
        .frame(maxWidth: 320)
        .background(Color(white: 0.12), in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.08)))
        .padding(24)
    }

    private var settingsSheet: some View {
        NavigationView {
            Form {
                Section(header: Text("服务器地址")) {
                    TextField(lanURL, text: $draft)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .font(.system(.footnote, design: .monospaced))
                    Button("局域网地址（同一 Wi-Fi，最快）") { draft = lanURL }
                    Button("公网地址（走 Cloudflare 隧道）") { draft = tunnelURL }
                }
                Section(footer: Text("局域网：手机和电脑连同一个 Wi-Fi。公网：电脑的隧道重启后地址会变，变了下不来就换回局域网。")) {
                    EmptyView()
                }
                Section {
                    Button("保存并重新加载") { saveAndReload() }
                }
                Section(footer: Text("LibreTV \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") · 播放器基于 WKWebView")) {
                    EmptyView()
                }
            }
            .navigationTitle("LibreTV 设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { showingSettings = false }
                }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    private func openSettings() {
        draft = serverURL
        showingSettings = true
    }

    private func saveAndReload() {
        let value = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        if !value.isEmpty, URL(string: value)?.scheme != nil {
            serverURL = value
            reloadToken = UUID()
        }
        showingSettings = false
    }
}

struct WebView: UIViewRepresentable {
    let urlString: String
    let reloadToken: UUID
    let state: BrowserState

    func makeCoordinator() -> Coordinator {
        Coordinator(state: state)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        config.websiteDataStore = .default()

        let web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = context.coordinator
        web.uiDelegate = context.coordinator
        web.allowsBackForwardNavigationGestures = true
        web.isOpaque = false
        web.backgroundColor = UIColor(red: 0.043, green: 0.063, blue: 0.102, alpha: 1.0)
        web.scrollView.backgroundColor = web.backgroundColor
        web.scrollView.contentInsetAdjustmentBehavior = .never

        context.coordinator.lastToken = reloadToken
        context.coordinator.load(urlString, in: web)
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {
        guard context.coordinator.lastToken != reloadToken else { return }
        context.coordinator.lastToken = reloadToken
        context.coordinator.load(urlString, in: web)
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        var lastToken: UUID?
        private let state: BrowserState

        init(state: BrowserState) {
            self.state = state
        }

        func load(_ urlString: String, in web: WKWebView) {
            let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let url = URL(string: trimmed), url.scheme != nil else {
                state.isLoading = false
                state.errorText = "地址格式不对，要带 http:// 或 https://"
                return
            }
            state.errorText = nil
            state.isLoading = true
            web.load(URLRequest(url: url))
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            state.isLoading = false
            state.errorText = nil
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            handle(error)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            handle(error)
        }

        private func handle(_ error: Error) {
            let nsError = error as NSError
            if nsError.code == NSURLErrorCancelled { return }
            state.isLoading = false
            state.errorText = "连不上（错误码 \(nsError.code)）。确认电脑开着 LibreTV，且手机和电脑在同一个 Wi-Fi。"
        }

        // target="_blank" / window.open 一律在当前 WebView 里打开
        func webView(_ webView: WKWebView,
                     createWebViewWith configuration: WKWebViewConfiguration,
                     for navigationAction: WKNavigationAction,
                     windowFeatures: WKWindowFeatures) -> WKWebView? {
            if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
                webView.load(URLRequest(url: url))
            }
            return nil
        }

        func webView(_ webView: WKWebView,
                     decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url, let scheme = url.scheme?.lowercased() else {
                decisionHandler(.allow)
                return
            }
            let internalSchemes = ["http", "https", "about", "blob", "data", "file", "javascript"]
            if internalSchemes.contains(scheme) {
                decisionHandler(.allow)
            } else {
                UIApplication.shared.open(url, options: [:], completionHandler: nil)
                decisionHandler(.cancel)
            }
        }
    }
}
