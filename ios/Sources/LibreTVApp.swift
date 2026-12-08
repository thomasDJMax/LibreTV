import SwiftUI
import WebKit

@main
struct LibreTVApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

struct RootView: View {
    @AppStorage("serverURL") private var serverURL: String = "http://192.168.8.174:8080/"
    @State private var draft: String = ""
    @State private var reloadToken: UUID = UUID()
    @State private var showingSettings = false

    var body: some View {
        ZStack(alignment: .topTrailing) {
            WebView(urlString: serverURL, reloadToken: reloadToken)
                .ignoresSafeArea()
            Button {
                draft = serverURL
                showingSettings = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(11)
                    .background(Color.black.opacity(0.45), in: Circle())
            }
            .padding(.top, 10)
            .padding(.trailing, 14)
        }
        .sheet(isPresented: $showingSettings) {
            settingsSheet
        }
    }

    private var settingsSheet: some View {
        NavigationView {
            Form {
                Section(header: Text("服务器地址")) {
                    TextField("http://192.168.8.174:8080/", text: $draft)
                        .keyboardType(.URL)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                    Button("使用局域网地址（同一 Wi-Fi）") {
                        draft = "http://192.168.8.174:8080/"
                    }
                }
                Section(footer: Text("局域网：手机与电脑连同一个 Wi-Fi。外网：填写公网访问地址（电脑重启后可能变化）。")) {
                    Button("保存并重新加载") {
                        let value = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !value.isEmpty, URL(string: value) != nil {
                            serverURL = value
                            reloadToken = UUID()
                        }
                        showingSettings = false
                    }
                }
                Section(footer: Text("LibreTV \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") · 播放器基于 WKWebView")) {
                    EmptyView()
                }
            }
            .navigationTitle("LibreTV 设置")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { showingSettings = false }
                }
            }
        }
        .navigationViewStyle(.stack)
    }
}

struct WebView: UIViewRepresentable {
    let urlString: String
    let reloadToken: UUID

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        config.websiteDataStore = .default()

        let web = WKWebView(frame: .zero, configuration: config)
        web.allowsBackForwardNavigationGestures = true
        web.isOpaque = false
        web.backgroundColor = UIColor(red: 0.043, green: 0.063, blue: 0.102, alpha: 1.0)
        web.scrollView.backgroundColor = web.backgroundColor
        web.scrollView.contentInsetAdjustmentBehavior = .never
        context.coordinator.lastToken = reloadToken
        if let url = URL(string: urlString) {
            web.load(URLRequest(url: url))
        }
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {
        guard context.coordinator.lastToken != reloadToken else { return }
        context.coordinator.lastToken = reloadToken
        if let url = URL(string: urlString) {
            web.load(URLRequest(url: url))
        }
    }

    final class Coordinator {
        var lastToken: UUID?
    }
}
