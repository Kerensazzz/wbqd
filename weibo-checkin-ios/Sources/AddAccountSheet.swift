import SwiftUI
import WebKit

enum AddMode: String, CaseIterable, Identifiable {
    case web = "网页登录"
    case paste = "粘贴 Cookie"

    var id: String { rawValue }
}

struct AddAccountSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var mode: AddMode = .web
    @State private var cookieText = ""
    @State private var submitting = false
    @State private var errorText = ""
    @State private var webLoading = true
    @State private var webError = ""
    @FocusState private var cookieFocused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("添加方式", selection: $mode) {
                    ForEach(AddMode.allCases) { m in
                        Text(m.rawValue).tag(m)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.top, 12)

                if !errorText.isEmpty {
                    HStack(spacing: 6) {
                        Image(systemName: "exclamationmark.triangle.fill")
                        Text(errorText)
                            .font(.system(size: 12, weight: .medium))
                            .lineLimit(3)
                        Spacer(minLength: 0)
                    }
                    .foregroundColor(Palette.fail)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(Palette.failBg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                }

                if mode == .web {
                    webPane
                } else {
                    pastePane
                }
            }
            .background(Palette.bg.ignoresSafeArea())
            .navigationTitle("添加微博账号")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") {
                        dismiss()
                    }
                }
            }
        }
    }

    // MARK: - 网页登录

    private var webPane: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "lock.shield.fill")
                    .foregroundColor(Palette.ok)
                Text("在下方页面登录微博，登录成功后会自动识别并添加账号。")
                    .font(.system(size: 12))
                    .foregroundColor(Palette.text2)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)

            ZStack(alignment: .top) {
                WebLoginView(
                    onCookie: { cookie in
                        handleWebCookie(cookie)
                    },
                    isLoading: $webLoading,
                    errorText: $webError
                )
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Palette.hair, lineWidth: 1)
                )
                .padding(.horizontal, 12)
                .padding(.bottom, 12)

                if webLoading || submitting {
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                        Text(submitting ? "正在验证登录…" : "页面加载中…")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(Palette.text2)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Palette.card, in: Capsule())
                    .shadow(color: Color.black.opacity(0.08), radius: 8, x: 0, y: 2)
                    .padding(.top, 8)
                }

                if !webError.isEmpty {
                    Text(webError)
                        .font(.system(size: 12))
                        .foregroundColor(Palette.fail)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Palette.failBg, in: Capsule())
                        .padding(.top, 8)
                }
            }
        }
    }

    private func handleWebCookie(_ cookie: String) {
        guard !submitting else { return }
        submit(cookie, fromWeb: true)
    }

    // MARK: - 粘贴 Cookie

    private var pastePane: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                stepCard
                TextEditor(text: $cookieText)
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundColor(Palette.text)
                    .scrollContentBackground(.hidden)
                    .frame(height: 150)
                    .padding(8)
                    .background(Palette.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(Palette.hairStrong, lineWidth: 1)
                    )
                    .focused($cookieFocused)
                Button {
                    cookieFocused = false
                    submit(cookieText, fromWeb: false)
                } label: {
                    HStack(spacing: 8) {
                        if submitting {
                            ProgressView()
                                .controlSize(.small)
                                .tint(.white)
                        }
                        Text(submitting ? "验证中…" : "验证并保存")
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(submitting || cookieText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var stepCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("如何获取 Cookie")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(Palette.text)
            stepRow(1, "电脑浏览器打开 m.weibo.cn 并登录")
            stepRow(2, "按 F12 打开开发者工具，切到 Network 面板并刷新页面")
            stepRow(3, "点任意一条请求，复制 Request Headers 里的 Cookie 整行")
            stepRow(4, "粘贴到下方（带 Cookie: 前缀也可以，会自动去掉）")
            Text("提示：iPhone 上推荐直接用「网页登录」，无需手动复制。")
                .font(.system(size: 12))
                .foregroundColor(Palette.text3)
        }
        .card(padding: 14)
    }

    private func stepRow(_ index: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("\(index)")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundColor(Palette.brand)
                .frame(width: 18, height: 18)
                .background(Palette.brandSoft, in: Circle())
            Text(text)
                .font(.system(size: 13))
                .foregroundColor(Palette.text2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    // MARK: - 提交

    private func submit(_ raw: String, fromWeb: Bool) {
        guard !submitting else { return }
        let cookie = WeiboClient.normalizeCookie(raw)
        guard !cookie.isEmpty else {
            errorText = "请粘贴 Cookie"
            return
        }
        submitting = true
        errorText = ""
        Task { @MainActor in
            do {
                let res = try await store.addAccount(cookie: cookie)
                submitting = false
                store.showToast(res.created ? "已添加账号：\(res.name)" : "已更新账号：\(res.name)")
                dismiss()
                Task { @MainActor in
                    do {
                        let count = try await store.refreshTopics(accountId: res.id)
                        store.showToast("\(res.name)：已同步 \(count) 个超话")
                    } catch {
                        store.showToast("同步超话失败：\(error.localizedDescription)")
                    }
                }
            } catch {
                submitting = false
                if fromWeb {
                    errorText = "登录状态还没有生效，请稍候重试：\(error.localizedDescription)"
                } else {
                    errorText = error.localizedDescription
                }
            }
        }
    }
}

// MARK: - 微博网页登录（WKWebView）

struct WebLoginView: UIViewRepresentable {
    var onCookie: (String) -> Void
    @Binding var isLoading: Bool
    @Binding var errorText: String

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.customUserAgent = WeiboClient.uaMobile
        webView.backgroundColor = UIColor(Palette.bg)
        webView.isOpaque = false
        context.coordinator.attach(to: webView)
        if let url = URL(string: "https://m.weibo.cn/") {
            webView.load(URLRequest(url: url))
        }
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        context.coordinator.parent = self
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKHTTPCookieStoreObserver {
        var parent: WebLoginView
        private var cookieStore: WKHTTPCookieStore?
        private var lastSentHeader = ""

        init(_ parent: WebLoginView) {
            self.parent = parent
        }

        func attach(to webView: WKWebView) {
            let cookieStore = webView.configuration.websiteDataStore.httpCookieStore
            self.cookieStore = cookieStore
            cookieStore.add(self)
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
                self?.checkCookies()
            }
        }

        deinit {
            cookieStore?.remove(self)
        }

        // WKHTTPCookieStoreObserver
        func cookiesDidChange(in cookieStore: WKHTTPCookieStore) {
            checkCookies(in: cookieStore)
        }

        // WKNavigationDelegate
        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            DispatchQueue.main.async {
                self.parent.isLoading = true
                self.parent.errorText = ""
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            DispatchQueue.main.async {
                self.parent.isLoading = false
            }
            checkCookies()
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            DispatchQueue.main.async {
                self.parent.isLoading = false
            }
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            DispatchQueue.main.async {
                self.parent.isLoading = false
                if (error as NSError).code != NSURLErrorCancelled {
                    self.parent.errorText = error.localizedDescription
                }
            }
        }

        private func checkCookies(in store: WKHTTPCookieStore? = nil) {
            let target = store ?? cookieStore
            target?.getAllCookies { [weak self] cookies in
                DispatchQueue.main.async {
                    self?.handle(cookies)
                }
            }
        }

        private func handle(_ cookies: [HTTPCookie]) {
            let weiboCookies = cookies.filter {
                $0.domain.contains("weibo") || $0.domain.contains("sina")
            }
            guard !weiboCookies.isEmpty else { return }
            let hasSub = weiboCookies.contains { $0.name == "SUB" && !$0.value.isEmpty }
            guard hasSub else { return }

            var byName: [String: String] = [:]
            for c in weiboCookies {
                byName[c.name] = c.value
            }
            let header = byName.keys.sorted().map { "\($0)=\(byName[$0] ?? "")" }.joined(separator: "; ")
            guard !header.isEmpty, header != lastSentHeader else { return }
            lastSentHeader = header
            self.parent.onCookie(header)
        }
    }
}
