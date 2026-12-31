import Foundation
import Combine
import SwiftUI

enum RunScope {
    case active
    case all
}

private struct TopicRef {
    let id: String
    let name: String
}

private struct RunTask {
    let accountId: String
    let accountName: String
    let items: [TopicRef]
}

@MainActor
final class AppStore: ObservableObject {
    @Published private(set) var data: AppData {
        didSet { save() }
    }
    @Published var runState = RunState()
    @Published var busyAccountId: String?
    @Published var toast: String?

    private let fileURL: URL

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return f
    }()

    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_Hans_CN")
        f.dateFormat = "M月d日 HH:mm"
        return f
    }()

    // MARK: - 初始化 / 持久化

    init() {
        let url = Self.makeFileURL()
        self.fileURL = url
        if let raw = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode(AppData.self, from: raw) {
            self.data = decoded
        } else {
            self.data = AppData(
                accounts: [],
                activeId: "",
                schedule: ScheduleSetting(enabled: false, time: "08:30"),
                history: [],
                lastRun: nil
            )
        }
        self.data.normalize()
    }

    private static func makeFileURL() -> URL {
        let fm = FileManager.default
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("WeiboCheckin", isDirectory: true)
        if !fm.fileExists(atPath: dir.path) {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true, attributes: nil)
        }
        return dir.appendingPathComponent("data.json")
    }

    private func save() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let raw = try? encoder.encode(data) else { return }
        try? raw.write(to: fileURL, options: .atomic)
    }

    private static func nowString() -> String {
        timeFormatter.string(from: Date())
    }

    private static func todayString() -> String {
        String(nowString().prefix(10))
    }

    private static func newId() -> String {
        String(UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(10))
    }

    static func parseTime(_ text: String) -> (hour: Int, minute: Int)? {
        let parts = text.split(separator: ":")
        guard parts.count == 2,
              let h = Int(parts[0]),
              let m = Int(parts[1]),
              h >= 0, h <= 23, m >= 0, m <= 59 else {
            return nil
        }
        return (h, m)
    }

    static func isValidTime(_ text: String) -> Bool {
        parseTime(text) != nil
    }

    // MARK: - 提示条

    func showToast(_ text: String) {
        toast = text
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            if self.toast == text {
                self.toast = nil
            }
        }
    }

    // MARK: - 账号读取

    var accounts: [Account] { data.accounts }

    var activeAccount: Account? {
        data.accounts.first(where: { $0.id == data.activeId }) ?? data.accounts.first
    }

    func account(id: String) -> Account? {
        data.accounts.first(where: { $0.id == id })
    }

    // MARK: - 账号管理

    func addAccount(cookie raw: String) async throws -> AddAccountResult {
        let cookie = WeiboClient.normalizeCookie(raw)
        guard !cookie.isEmpty else {
            throw WeiboError.message("请粘贴 Cookie")
        }
        let client = WeiboClient(cookie: cookie)
        let info = try await client.checkLogin()
        guard info.ok else {
            throw WeiboError.message("Cookie 无效或已失效。请先在浏览器登录 m.weibo.cn，再复制完整 Cookie。")
        }
        let uid = info.uid
        let name = info.name

        var matchIndex: Int?
        if !uid.isEmpty {
            matchIndex = data.accounts.firstIndex(where: { $0.user.uid == uid })
        }
        if matchIndex == nil {
            matchIndex = data.accounts.firstIndex(where: { $0.cookie == cookie })
        }

        if let idx = matchIndex {
            data.accounts[idx].cookie = cookie
            if !name.isEmpty {
                data.accounts[idx].user.name = name
            }
            if !uid.isEmpty {
                data.accounts[idx].user.uid = uid
            }
            data.accounts[idx].status = .ok
            data.activeId = data.accounts[idx].id
            let finalName = data.accounts[idx].user.name
            return AddAccountResult(id: data.accounts[idx].id, name: finalName, created: false)
        }

        let acc = Account(
            id: Self.newId(),
            cookie: cookie,
            user: WeiboUser(name: name.isEmpty ? "微博账号" : name, uid: uid),
            topics: [],
            selected: [],
            lastAutoDate: "",
            status: .ok,
            createdAt: Self.nowString()
        )
        data.accounts.append(acc)
        data.activeId = acc.id
        return AddAccountResult(id: acc.id, name: acc.user.name, created: true)
    }

    func setActive(id: String) {
        guard data.accounts.contains(where: { $0.id == id }) else { return }
        data.activeId = id
    }

    func removeAccount(id: String) {
        data.accounts.removeAll(where: { $0.id == id })
        if !data.accounts.contains(where: { $0.id == data.activeId }) {
            data.activeId = data.accounts.first?.id ?? ""
        }
    }

    // MARK: - 超话列表 / 勾选

    func refreshTopics(accountId: String) async throws -> Int {
        guard let acc = account(id: accountId) else {
            throw WeiboError.message("账号不存在")
        }
        guard !acc.cookie.isEmpty else {
            throw WeiboError.message("该账号尚未配置 Cookie")
        }
        busyAccountId = accountId
        defer { busyAccountId = nil }

        let client = WeiboClient(cookie: acc.cookie)
        do {
            let topics = try await client.fetchTopics()
            guard let idx = data.accounts.firstIndex(where: { $0.id == accountId }) else {
                return 0
            }
            var oldMap: [String: Topic] = [:]
            for t in data.accounts[idx].topics {
                oldMap[t.id] = t
            }
            var newList: [Topic] = []
            for t in topics {
                var nt = t
                if let old = oldMap[t.id] {
                    nt.lastStatus = old.lastStatus
                    nt.lastMessage = old.lastMessage
                    nt.lastTime = old.lastTime
                    if old.signed {
                        nt.signed = true
                    }
                }
                newList.append(nt)
            }
            data.accounts[idx].topics = newList
            let valid = Set(newList.map { $0.id })
            data.accounts[idx].selected = data.accounts[idx].selected.filter { valid.contains($0) }
            data.accounts[idx].status = .ok
            return newList.count
        } catch let err as WeiboError {
            if case .loginExpired = err {
                if let idx = data.accounts.firstIndex(where: { $0.id == accountId }) {
                    data.accounts[idx].status = .expired
                }
            }
            throw err
        }
    }

    func setSelection(accountId: String, ids: [String]) {
        guard let idx = data.accounts.firstIndex(where: { $0.id == accountId }) else { return }
        let valid = Set(data.accounts[idx].topics.map { $0.id })
        var seen = Set<String>()
        var result: [String] = []
        for id in ids {
            if valid.contains(id) && !seen.contains(id) {
                seen.insert(id)
                result.append(id)
            }
        }
        data.accounts[idx].selected = result
    }

    func toggleSelection(accountId: String, topicId: String) {
        guard let idx = data.accounts.firstIndex(where: { $0.id == accountId }) else { return }
        if let pos = data.accounts[idx].selected.firstIndex(of: topicId) {
            data.accounts[idx].selected.remove(at: pos)
        } else if data.accounts[idx].topics.contains(where: { $0.id == topicId }) {
            data.accounts[idx].selected.append(topicId)
        }
    }

    func clearHistory() {
        data.history = []
    }

    // MARK: - 自动签到设置

    @discardableResult
    func setSchedule(enabled: Bool, time: String) -> Bool {
        guard Self.isValidTime(time) else {
            showToast("时间格式应为 HH:MM")
            return false
        }
        if enabled && !data.accounts.contains(where: { !$0.selected.isEmpty }) {
            showToast("请先添加账号并勾选超话，再开启自动签到")
            return false
        }
        data.schedule = ScheduleSetting(enabled: enabled, time: time)
        return true
    }

    var nextRunText: String {
        guard data.schedule.enabled else { return "未开启" }
        let eligible = data.accounts.filter { !$0.selected.isEmpty }
        guard !eligible.isEmpty, let hm = Self.parseTime(data.schedule.time) else {
            return "暂无（先勾选超话）"
        }
        let today = Self.todayString()
        let pending = eligible.contains { $0.lastAutoDate != today }
        let cal = Calendar.current
        let now = Date()
        var comps = cal.dateComponents([.year, .month, .day], from: now)
        comps.hour = hm.hour
        comps.minute = hm.minute
        comps.second = 0
        let target = cal.date(from: comps) ?? now
        if pending {
            if target <= now {
                return "今天 \(data.schedule.time)（打开 App 时自动执行）"
            }
            return Self.dayFormatter.string(from: target)
        }
        let tomorrow = cal.date(byAdding: .day, value: 1, to: target) ?? target
        return Self.dayFormatter.string(from: tomorrow)
    }

    // MARK: - 签到任务

    @discardableResult
    func runCheckin(scope: RunScope, trigger: String = "manual", accountId: String? = nil) async -> Bool {
        guard !runState.running else {
            showToast("已有签到任务在运行，请稍候")
            return false
        }
        guard !data.accounts.isEmpty else {
            showToast("请先添加微博账号")
            return false
        }
        let tasks = buildTasks(scope: scope, accountId: accountId)
        let total = tasks.reduce(0) { $0 + $1.items.count }
        guard total > 0 else {
            showToast(scope == .all ? "还没有账号勾选超话，请先选择要签到的超话" : "请先勾选要签到的超话")
            return false
        }

        runState = RunState(
            running: true,
            trigger: trigger,
            total: total,
            done: 0,
            currentTopic: "",
            currentAccount: "",
            results: [],
            startedAt: Self.nowString(),
            finishedAt: "",
            summary: nil
        )
        await execute(tasks: tasks, trigger: trigger)
        return true
    }

    private func buildTasks(scope: RunScope, accountId: String?) -> [RunTask] {
        var targets: [Account] = []
        if scope == .all {
            targets = data.accounts.filter { !$0.selected.isEmpty }
        } else {
            var chosen: Account?
            if let accountId = accountId {
                chosen = account(id: accountId)
            }
            if chosen == nil {
                chosen = activeAccount
            }
            if let acc = chosen, !acc.selected.isEmpty {
                targets = [acc]
            }
        }

        var tasks: [RunTask] = []
        for acc in targets {
            var nameMap: [String: String] = [:]
            for t in acc.topics {
                nameMap[t.id] = t.name
            }
            var seen = Set<String>()
            var items: [TopicRef] = []
            for tid in acc.selected {
                if seen.contains(tid) { continue }
                seen.insert(tid)
                items.append(TopicRef(id: tid, name: nameMap[tid] ?? tid))
            }
            if !items.isEmpty {
                tasks.append(RunTask(accountId: acc.id, accountName: acc.user.name, items: items))
            }
        }
        return tasks
    }

    private func execute(tasks: [RunTask], trigger: String) async {
        let total = tasks.reduce(0) { $0 + $1.items.count }
        var done = 0

        for task in tasks {
            runState.currentAccount = task.accountName
            guard let acc = account(id: task.accountId), !acc.cookie.isEmpty else {
                for item in task.items {
                    done += 1
                    record(
                        accountId: task.accountId,
                        accountName: task.accountName,
                        topicId: item.id,
                        topicName: item.name,
                        status: "failed",
                        message: "尚未配置 Cookie",
                        trigger: trigger,
                        done: done
                    )
                }
                continue
            }

            let client = WeiboClient(cookie: acc.cookie)
            var expired = false
            for item in task.items {
                runState.currentTopic = item.name
                let res = await client.checkin(pageId: item.id)
                done += 1
                record(
                    accountId: task.accountId,
                    accountName: task.accountName,
                    topicId: item.id,
                    topicName: item.name,
                    status: res.status,
                    message: res.message,
                    trigger: trigger,
                    done: done
                )
                if res.status == "expired" {
                    expired = true
                    break
                }
                if done < total {
                    let delay = Double.random(in: 1.6...3.6)
                    try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                }
            }

            if let idx = data.accounts.firstIndex(where: { $0.id == task.accountId }) {
                if expired {
                    data.accounts[idx].status = .expired
                }
                if trigger == "auto" {
                    data.accounts[idx].lastAutoDate = Self.todayString()
                }
            }
        }

        let results = runState.results
        let summary = RunSummary(
            time: Self.nowString(),
            trigger: trigger,
            accounts: tasks.count,
            total: total,
            processed: results.count,
            success: results.filter { $0.status == "success" }.count,
            already: results.filter { $0.status == "already" }.count,
            failed: results.filter { $0.status == "failed" || $0.status == "expired" }.count,
            expired: results.contains { $0.status == "expired" }
        )
        data.lastRun = summary
        runState.summary = summary
        runState.running = false
        runState.currentTopic = ""
        runState.currentAccount = ""
        runState.finishedAt = Self.nowString()
    }

    private func record(
        accountId: String,
        accountName: String,
        topicId: String,
        topicName: String,
        status: String,
        message: String,
        trigger: String,
        done: Int
    ) {
        let ts = Self.nowString()
        runState.done = done
        runState.results.append(
            RunResult(
                accountId: accountId,
                accountName: accountName,
                topicId: topicId,
                topicName: topicName,
                status: status,
                message: message,
                time: ts
            )
        )

        if let idx = data.accounts.firstIndex(where: { $0.id == accountId }) {
            if let tIdx = data.accounts[idx].topics.firstIndex(where: { $0.id == topicId }) {
                data.accounts[idx].topics[tIdx].lastStatus = status
                data.accounts[idx].topics[tIdx].lastTime = ts
                data.accounts[idx].topics[tIdx].lastMessage = message
                if status == "success" || status == "already" {
                    data.accounts[idx].topics[tIdx].signed = true
                }
            }
            if status == "expired" {
                data.accounts[idx].status = .expired
            } else if status == "success" || status == "already" {
                data.accounts[idx].status = .ok
            }
        }

        data.history.append(
            HistoryItem(
                id: UUID().uuidString,
                time: ts,
                accountId: accountId,
                accountName: accountName,
                topicId: topicId,
                topicName: topicName,
                status: status,
                message: message,
                trigger: trigger
            )
        )
        if data.history.count > 500 {
            data.history.removeFirst(data.history.count - 500)
        }
    }

    /// 打开 App / 回到前台时调用：若已过当天设定时间且还有账号没自动签到，则立即补跑
    func autoTickIfNeeded() async {
        guard data.schedule.enabled, !runState.running else { return }
        guard let hm = Self.parseTime(data.schedule.time) else { return }
        let comps = Calendar.current.dateComponents([.hour, .minute], from: Date())
        let nowMinutes = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
        if nowMinutes < hm.hour * 60 + hm.minute {
            return
        }
        let today = Self.todayString()
        let pending = data.accounts.contains { !$0.selected.isEmpty && $0.lastAutoDate != today }
        guard pending else { return }
        _ = await runCheckin(scope: .all, trigger: "auto")
    }
}
