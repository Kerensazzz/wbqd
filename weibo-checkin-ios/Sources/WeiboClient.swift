import Foundation

// MARK: - 错误

enum WeiboError: LocalizedError {
    case loginExpired(String)
    case message(String)

    var errorDescription: String? {
        switch self {
        case .loginExpired(let msg):
            return msg.isEmpty ? "登录已失效，请更新 Cookie" : msg
        case .message(let msg):
            return msg
        }
    }
}

// MARK: - 返回结构

struct LoginInfo {
    var ok: Bool
    var name: String
    var uid: String
}

struct CheckinOutcome {
    var status: String
    var message: String
}

// MARK: - 微博客户端

/// 微博超话客户端（直接调用微博 H5 / PC 网页端接口，使用账号自己的 Cookie）：
/// - 登录校验：GET  https://m.weibo.cn/api/config
/// - 关注超话：GET  https://m.weibo.cn/api/container/getIndex?containerid=100803_-_followsuper
/// - 签到（优先，PC 新版）：POST https://weibo.com/ajax_proxy/chaohua/page/checkin
/// - 签到（备用，PC 旧版）：GET  https://weibo.com/p/aj/general/button
struct WeiboClient {
    let cookie: String

    static let uaPC = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36"
    static let uaMobile = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"

    private let session: URLSession

    private enum Method {
        case get
        case post
    }

    init(cookie: String) {
        self.cookie = WeiboClient.normalizeCookie(cookie)
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 25
        config.httpShouldSetCookies = false
        config.httpCookieAcceptPolicy = .never
        config.httpCookieStorage = nil
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        self.session = URLSession(configuration: config)
    }

    // MARK: - Cookie 规范化

    static func normalizeCookie(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        // 容忍用户把 "Cookie:" 前缀一起粘贴进来
        if let range = s.range(of: "^cookie\\s*:\\s*", options: [.regularExpression, .caseInsensitive]) {
            s.removeSubrange(range)
        }
        // 去掉多余换行
        let parts = s
            .split(whereSeparator: { $0 == "\n" || $0 == "\r" })
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return parts.joined(separator: " ")
    }

    // MARK: - 登录校验

    func checkLogin() async throws -> LoginInfo {
        guard !cookie.isEmpty else {
            throw WeiboError.message("请粘贴 Cookie")
        }
        guard let url = URL(string: "https://m.weibo.cn/api/config") else {
            throw WeiboError.message("接口地址错误")
        }
        let req = makeRequest(
            url: url,
            headers: ["X-Requested-With": "XMLHttpRequest"],
            mobile: true
        )
        let data = try await fetchJSON(req)
        let ok = Self.intValue(data["ok"]) == 1
        let d = data["data"] as? [String: Any] ?? [:]
        let login = Self.boolValue(d["login"])
        if ok && login {
            let user = d["user"] as? [String: Any] ?? [:]
            return LoginInfo(
                ok: true,
                name: Self.stringValue(user["screen_name"]),
                uid: Self.stringValue(user["id"])
            )
        }
        return LoginInfo(ok: false, name: "", uid: "")
    }

    // MARK: - 获取"我关注的超话"

    func fetchTopics(maxPages: Int = 30) async throws -> [Topic] {
        guard !cookie.isEmpty else {
            throw WeiboError.message("请粘贴 Cookie")
        }
        var topics: [Topic] = []
        var seen = Set<String>()
        var sinceId = ""
        var first = true

        for _ in 0..<maxPages {
            var comps = URLComponents(string: "https://m.weibo.cn/api/container/getIndex")
            var query = [URLQueryItem(name: "containerid", value: "100803_-_followsuper")]
            if !sinceId.isEmpty {
                query.append(URLQueryItem(name: "since_id", value: sinceId))
            }
            comps?.queryItems = query
            guard let url = comps?.url else { break }

            let req = makeRequest(
                url: url,
                headers: ["X-Requested-With": "XMLHttpRequest"],
                mobile: true
            )
            let data = try await fetchJSON(req)

            if Self.intValue(data["ok"]) != 1 {
                if first {
                    let rawMsg = Self.stringValue(data["msg"])
                    let msg = rawMsg.isEmpty ? Self.stringValue(data["errmsg"]) : rawMsg
                    if msg.contains("登录") || Self.intValue(data["ok"]) == -100 {
                        throw WeiboError.loginExpired(msg.isEmpty ? "登录已失效，请重新粘贴 Cookie" : msg)
                    }
                    throw WeiboError.message(msg.isEmpty ? "获取超话列表失败" : msg)
                }
                break
            }
            first = false

            let d = data["data"] as? [String: Any] ?? [:]
            let cards = d["cards"] as? [[String: Any]] ?? []
            for card in cards {
                var items = card["card_group"] as? [[String: Any]] ?? []
                if items.isEmpty && Self.looksLikeTopic(card) {
                    items = [card]
                }
                for item in items where Self.looksLikeTopic(item) {
                    if let topic = Self.parseTopic(item), !seen.contains(topic.id) {
                        seen.insert(topic.id)
                        topics.append(topic)
                    }
                }
            }

            let info = d["cardlistInfo"] as? [String: Any] ?? [:]
            let next = Self.stringValue(info["since_id"])
            if next.isEmpty {
                break
            }
            sinceId = next
            let delay = Double.random(in: 0.6...1.2)
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
        }
        return topics
    }

    private static func looksLikeTopic(_ item: [String: Any]) -> Bool {
        if stringValue(item["card_type"]) == "8" {
            return true
        }
        let title = stringValue(item["title_sub"])
        let scheme = stringValue(item["scheme"])
        return !title.isEmpty && !scheme.isEmpty
    }

    private static func parseTopic(_ item: [String: Any]) -> Topic? {
        let scheme = stringValue(item["scheme"])
        var name = stringValue(item["title_sub"]).trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty {
            name = stringValue(item["title"]).trimmingCharacters(in: .whitespacesAndNewlines)
        }

        // 超话 ID（containerid，形如 100808xxxxxxxx）
        var pid = ""
        if let m = firstMatch(pattern: "containerid=(100808[0-9a-zA-Z]+)", in: scheme) {
            pid = m
        }
        if pid.isEmpty,
           let blobData = try? JSONSerialization.data(withJSONObject: item),
           let blob = String(data: blobData, encoding: .utf8),
           let m = firstMatch(pattern: "(100808[0-9a-f]{16,})", in: blob, caseInsensitive: true) {
            pid = m
        }
        if pid.isEmpty {
            // 实在拿不到 containerid 时用名字兜底（签到会失败并给出提示）
            pid = "name:" + name
        }
        if name.isEmpty {
            name = pid
        }

        // 等级
        var level = ""
        let desc = stringValue(item["desc1"]) + " " + stringValue(item["desc2"])
        if let m = firstMatch(pattern: "Lv\\.?\\s*(\\d+)", in: desc) {
            level = m
        }

        // 按钮状态
        var signed = false
        let buttons = item["buttons"] as? [[String: Any]] ?? []
        for b in buttons {
            let bname = stringValue(b["name"])
            if bname.contains("已签") || bname.contains("明日") || bname.contains("已打卡") {
                signed = true
            }
        }

        return Topic(
            id: pid,
            name: name,
            level: level,
            signed: signed,
            lastStatus: "",
            lastMessage: "",
            lastTime: ""
        )
    }

    // MARK: - 签到

    /// 给一个超话签到，永不抛错；返回 status: success / already / expired / failed
    func checkin(pageId: String) async -> CheckinOutcome {
        var errors: [String] = []

        // 通道一：PC 新版 ajax_proxy 接口
        do {
            guard let url = URL(string: "https://weibo.com/ajax_proxy/chaohua/page/checkin") else {
                throw WeiboError.message("接口地址错误")
            }
            let form: [(String, String)] = [
                ("scene_id", "pc_checkin"),
                ("page_id", pageId),
                ("timezone", "Asia/Shanghai"),
                ("lang", "zh-cn"),
                ("plat", "Win32"),
                ("ua", Self.uaPC),
            ]
            let req = makeRequest(
                url: url,
                method: .post,
                form: form,
                headers: [
                    "Referer": "https://weibo.com/p/\(pageId)",
                    "X-Requested-With": "XMLHttpRequest",
                ]
            )
            let data = try await fetchJSON(req)
            if let res = Self.interpret(data) {
                return res
            }
            errors.append("新接口返回异常：" + String(String(describing: data).prefix(120)))
        } catch {
            errors.append("新接口失败：" + String(error.localizedDescription.prefix(120)))
        }

        // 通道二：PC 旧版 general/button 接口
        do {
            var comps = URLComponents(string: "https://weibo.com/p/aj/general/button")
            let millis = Int(Date().timeIntervalSince1970 * 1000)
            let qs: [(String, String)] = [
                ("ajwvr", "6"),
                ("api", "http://i.huati.weibo.com/aj/super/checkin"),
                ("texta", "签到"),
                ("textb", "已签到"),
                ("status", "0"),
                ("id", pageId),
                ("location", "page_100808_super_index"),
                ("timezone", "GMT+0800"),
                ("lang", "zh-cn"),
                ("plat", "Win32"),
                ("ua", Self.uaPC),
                ("screen", "1920*1080"),
                ("__rnd", String(millis)),
            ]
            comps?.percentEncodedQuery = Self.formEncode(qs, plusForSpace: false)
            if let url = comps?.url {
                let req = makeRequest(
                    url: url,
                    headers: [
                        "Referer": "https://weibo.com/p/\(pageId)",
                        "X-Requested-With": "XMLHttpRequest",
                    ]
                )
                let data = try await fetchJSON(req)
                if let res = Self.interpret(data) {
                    return res
                }
                errors.append("旧接口返回异常：" + String(String(describing: data).prefix(120)))
            } else {
                errors.append("旧接口失败：URL 构造失败")
            }
        } catch {
            errors.append("旧接口失败：" + String(error.localizedDescription.prefix(120)))
        }

        return CheckinOutcome(
            status: "failed",
            message: String(errors.joined(separator: "；").prefix(300))
        )
    }

    /// 把接口返回统一成 status / message
    private static func interpret(_ data: [String: Any]) -> CheckinOutcome? {
        let code = stringValue(data["code"])
        var msg = stringValue(data["msg"])
        if msg.isEmpty {
            msg = stringValue(data["message"])
        }

        if code == "382004" || (msg.contains("已签") && !msg.contains("签到成功")) {
            return CheckinOutcome(status: "already", message: msg.isEmpty ? "今天已签到" : msg)
        }
        if msg.contains("登录") || code == "-100" || code == "100003" {
            return CheckinOutcome(status: "expired", message: msg.isEmpty ? "登录已失效，请更新 Cookie" : msg)
        }
        if code == "0" || code == "100000" || msg.contains("签到成功") {
            if msg.contains("失败") {
                return CheckinOutcome(status: "failed", message: msg)
            }
            return CheckinOutcome(status: "success", message: msg.isEmpty ? "签到成功" : msg)
        }
        if !msg.isEmpty {
            return CheckinOutcome(status: "failed", message: msg)
        }
        return nil
    }

    // MARK: - 底层请求

    private func makeRequest(
        url: URL,
        method: Method = .get,
        form: [(String, String)]? = nil,
        headers: [String: String] = [:],
        mobile: Bool = false
    ) -> URLRequest {
        var req = URLRequest(url: url)
        req.httpMethod = method == .post ? "POST" : "GET"
        req.timeoutInterval = 15
        req.setValue(cookie, forHTTPHeaderField: "Cookie")
        req.setValue(mobile ? Self.uaMobile : Self.uaPC, forHTTPHeaderField: "User-Agent")
        req.setValue("*/*", forHTTPHeaderField: "Accept")
        req.setValue("zh-CN,zh;q=0.9", forHTTPHeaderField: "Accept-Language")
        req.setValue(mobile ? "https://m.weibo.cn/" : "https://weibo.com/", forHTTPHeaderField: "Referer")
        for (k, v) in headers {
            req.setValue(v, forHTTPHeaderField: k)
        }
        if let form = form {
            req.setValue("application/x-www-form-urlencoded; charset=UTF-8", forHTTPHeaderField: "Content-Type")
            req.httpBody = Self.formEncode(form).data(using: .utf8)
        }
        return req
    }

    private func fetchJSON(_ request: URLRequest) async throws -> [String: Any] {
        let data = try await send(request)
        guard let obj = try? JSONSerialization.jsonObject(with: data),
              let dict = obj as? [String: Any] else {
            throw WeiboError.message("接口返回的不是 JSON（可能被风控拦截或登录已失效）")
        }
        return dict
    }

    private func send(_ request: URLRequest) async throws -> Data {
        do {
            let (data, response) = try await session.data(for: request)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                let detail = String(Self.decodeText(data).prefix(80))
                throw WeiboError.message("请求失败 HTTP \(http.statusCode) \(detail)")
            }
            return data
        } catch let err as WeiboError {
            throw err
        } catch let err as URLError {
            if err.code == .timedOut {
                throw WeiboError.message("请求超时，请检查网络")
            }
            throw WeiboError.message("网络错误：\(err.localizedDescription)")
        } catch is CancellationError {
            throw WeiboError.message("任务已取消")
        } catch {
            throw WeiboError.message("请求失败：\(error.localizedDescription)")
        }
    }

    private static func decodeText(_ data: Data) -> String {
        if let s = String(data: data, encoding: .utf8) {
            return s
        }
        let gbRaw = CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue))
        if let s = String(data: data, encoding: String.Encoding(rawValue: gbRaw)) {
            return s
        }
        return String(decoding: data, as: UTF8.self)
    }

    // MARK: - 表单编码 / 取值

    private static func formEncode(_ pairs: [(String, String)], plusForSpace: Bool = true) -> String {
        var parts: [String] = []
        for (k, v) in pairs {
            parts.append(percentEncode(k, plusForSpace: plusForSpace) + "=" + percentEncode(v, plusForSpace: plusForSpace))
        }
        return parts.joined(separator: "&")
    }

    private static func percentEncode(_ s: String, plusForSpace: Bool) -> String {
        var allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._*")
        if plusForSpace {
            allowed.insert(charactersIn: " ")
        }
        let encoded = s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s
        return plusForSpace ? encoded.replacingOccurrences(of: " ", with: "+") : encoded
    }

    private static func firstMatch(pattern: String, in text: String, caseInsensitive: Bool = false) -> String? {
        guard let regex = try? NSRegularExpression(
            pattern: pattern,
            options: caseInsensitive ? [.caseInsensitive] : []
        ) else {
            return nil
        }
        let ns = text as NSString
        guard let m = regex.firstMatch(in: text, options: [], range: NSRange(location: 0, length: ns.length)),
              m.numberOfRanges > 1 else {
            return nil
        }
        return ns.substring(with: m.range(at: 1))
    }

    private static func stringValue(_ any: Any?) -> String {
        if let s = any as? String {
            return s
        }
        if let n = any as? NSNumber {
            return n.stringValue
        }
        return ""
    }

    private static func intValue(_ any: Any?) -> Int {
        if let n = any as? NSNumber {
            return n.intValue
        }
        if let s = any as? String {
            return Int(s.trimmingCharacters(in: .whitespaces)) ?? 0
        }
        return 0
    }

    private static func boolValue(_ any: Any?) -> Bool {
        if let n = any as? NSNumber {
            return n.boolValue
        }
        if let s = any as? String {
            return s == "1" || s.lowercased() == "true"
        }
        return false
    }
}
