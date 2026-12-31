import Foundation

// MARK: - 账号与超话

struct WeiboUser: Codable, Equatable {
    var name: String
    var uid: String
}

struct Topic: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var level: String
    var signed: Bool
    var lastStatus: String
    var lastMessage: String
    var lastTime: String
}

enum AccountStatus: String, Codable {
    case ok
    case expired
}

struct Account: Codable, Identifiable, Equatable {
    var id: String
    var cookie: String
    var user: WeiboUser
    var topics: [Topic]
    var selected: [String]
    var lastAutoDate: String
    var status: AccountStatus
    var createdAt: String
}

// MARK: - 设置与记录

struct ScheduleSetting: Codable, Equatable {
    var enabled: Bool
    var time: String
}

struct HistoryItem: Codable, Identifiable, Equatable {
    var id: String
    var time: String
    var accountId: String
    var accountName: String
    var topicId: String
    var topicName: String
    var status: String
    var message: String
    var trigger: String
}

struct RunSummary: Codable, Equatable {
    var time: String
    var trigger: String
    var accounts: Int
    var total: Int
    var processed: Int
    var success: Int
    var already: Int
    var failed: Int
    var expired: Bool
}

struct AppData: Codable {
    var accounts: [Account]
    var activeId: String
    var schedule: ScheduleSetting
    var history: [HistoryItem]
    var lastRun: RunSummary?

    mutating func normalize() {
        if !accounts.contains(where: { $0.id == activeId }) {
            activeId = accounts.first?.id ?? ""
        }
        if history.count > 500 {
            history.removeFirst(history.count - 500)
        }
    }
}

// MARK: - 运行时状态

struct RunResult: Identifiable, Equatable {
    var id: String { "\(accountId)|\(topicId)|\(time)" }
    var accountId: String
    var accountName: String
    var topicId: String
    var topicName: String
    var status: String
    var message: String
    var time: String
}

struct RunState: Equatable {
    var running: Bool = false
    var trigger: String = ""
    var total: Int = 0
    var done: Int = 0
    var currentTopic: String = ""
    var currentAccount: String = ""
    var results: [RunResult] = []
    var startedAt: String = ""
    var finishedAt: String = ""
    var summary: RunSummary? = nil
}

struct AddAccountResult {
    var id: String
    var name: String
    var created: Bool
}
