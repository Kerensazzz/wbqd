import SwiftUI

struct MeView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showAddSheet = false
    @State private var pendingDeleteId: String?
    @State private var confirmClearHistory = false

    private var totalSelected: Int {
        store.accounts.reduce(0) { $0 + $1.selected.count }
    }

    private var historyItems: [HistoryItem] {
        Array(store.data.history.suffix(30).reversed())
    }

    var body: some View {
        ZStack {
            Palette.bg.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 16) {
                    header
                    accountsCard
                    scheduleCard
                    historyCard
                    Color.clear.frame(height: 76)
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
            }
        }
        .sheet(isPresented: $showAddSheet) {
            AddAccountSheet()
        }
        .confirmationDialog(
            "删除账号",
            isPresented: deleteBinding,
            titleVisibility: .visible
        ) {
            Button("删除", role: .destructive) {
                if let id = pendingDeleteId {
                    store.removeAccount(id: id)
                }
                pendingDeleteId = nil
            }
            Button("取消", role: .cancel) {
                pendingDeleteId = nil
            }
        } message: {
            Text("将同时清除该账号的 Cookie、超话勾选与记录，无法恢复。")
        }
        .confirmationDialog(
            "清空签到记录",
            isPresented: $confirmClearHistory,
            titleVisibility: .visible
        ) {
            Button("清空", role: .destructive) {
                store.clearHistory()
            }
            Button("取消", role: .cancel) {
            }
        } message: {
            Text("只清空历史记录，不影响账号和超话勾选。")
        }
    }

    // MARK: - 头部

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text("我的")
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .foregroundColor(Palette.text)
                Text("共 \(store.accounts.count) 个账号 · 已选 \(totalSelected) 个超话")
                    .font(.system(size: 13))
                    .foregroundColor(Palette.text2)
            }
            Spacer()
        }
        .padding(.horizontal, 4)
    }

    // MARK: - 账号管理

    private var accountsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("账号管理")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(Palette.text)
                Spacer()
                Text("点头像切换账号")
                    .font(.system(size: 11))
                    .foregroundColor(Palette.text3)
            }
            if store.accounts.isEmpty {
                Text("还没有账号，点击下方按钮添加。")
                    .font(.system(size: 13))
                    .foregroundColor(Palette.text2)
                    .padding(.vertical, 4)
            } else {
                VStack(spacing: 0) {
                    ForEach(store.accounts) { acc in
                        accountRow(acc)
                        if acc.id != store.accounts.last?.id {
                            Hairline()
                        }
                    }
                }
            }
            Button {
                showAddSheet = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus.circle.fill")
                    Text("添加微博账号")
                }
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .card(padding: 16)
    }

    private func accountRow(_ acc: Account) -> some View {
        let isActive = store.activeAccount?.id == acc.id
        return HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Palette.brandSoft)
                    .frame(width: 44, height: 44)
                Text(initial(acc.user.name))
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundColor(Palette.brand)
            }
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(acc.user.name)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(Palette.text)
                        .lineLimit(1)
                    if isActive {
                        Text("当前")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Palette.brand, in: Capsule())
                    }
                }
                HStack(spacing: 6) {
                    Text("已选 \(acc.selected.count) / 超话 \(acc.topics.count)")
                        .font(.system(size: 12))
                        .foregroundColor(Palette.text2)
                    if acc.status == .expired {
                        Text("登录失效")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(Palette.fail)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Palette.failBg, in: Capsule())
                    }
                }
            }
            Spacer(minLength: 4)
            Button {
                pendingDeleteId = acc.id
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Palette.text3)
                    .frame(width: 34, height: 34)
                    .background(Palette.soft, in: Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .onTapGesture {
            if !isActive {
                store.setActive(id: acc.id)
            }
        }
    }

    private var deleteBinding: Binding<Bool> {
        Binding<Bool>(
            get: { pendingDeleteId != nil },
            set: { newValue in
                if !newValue {
                    pendingDeleteId = nil
                }
            }
        )
    }

    // MARK: - 自动签到

    private var toggleBinding: Binding<Bool> {
        Binding<Bool>(
            get: { store.data.schedule.enabled },
            set: { newValue in
                store.setSchedule(enabled: newValue, time: store.data.schedule.time)
            }
        )
    }

    private var timeBinding: Binding<Date> {
        Binding<Date>(
            get: { MeView.dateFromHHMM(store.data.schedule.time) },
            set: { newDate in
                let comps = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                let text = String(format: "%02d:%02d", comps.hour ?? 8, comps.minute ?? 30)
                store.setSchedule(enabled: store.data.schedule.enabled, time: text)
            }
        )
    }

    static func dateFromHHMM(_ text: String) -> Date {
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        let parts = text.split(separator: ":")
        if parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]) {
            comps.hour = h
            comps.minute = m
        } else {
            comps.hour = 8
            comps.minute = 30
        }
        comps.second = 0
        return Calendar.current.date(from: comps) ?? Date()
    }

    private var scheduleCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("自动签到")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(Palette.text)
                Spacer()
                Toggle("", isOn: toggleBinding)
                    .labelsHidden()
                    .tint(Palette.brand)
            }
            HStack(spacing: 8) {
                Image(systemName: "clock")
                    .foregroundColor(Palette.text2)
                Text("每天")
                    .font(.system(size: 14))
                    .foregroundColor(Palette.text)
                Spacer()
                DatePicker(
                    "",
                    selection: timeBinding,
                    displayedComponents: .hourAndMinute
                )
                .labelsHidden()
                .environment(\.locale, Locale(identifier: "zh_CN"))
            }
            HStack(spacing: 6) {
                Image(systemName: "calendar.badge.clock")
                    .font(.system(size: 11))
                    .foregroundColor(Palette.text3)
                Text("下次：\(store.nextRunText)")
                    .font(.system(size: 12))
                    .foregroundColor(Palette.text2)
                Spacer(minLength: 0)
            }
            Text("iOS 不允许应用后台常驻：打开 App 时会自动补跑当天错过的签到。如需真正的后台定时，可配合电脑端版本使用。")
                .font(.system(size: 11))
                .foregroundColor(Palette.text3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card(padding: 16)
    }

    // MARK: - 签到记录

    private var historyCard: some View {
        let items = historyItems
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("签到记录")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(Palette.text)
                Spacer()
                if !store.data.history.isEmpty {
                    Button("清空") {
                        confirmClearHistory = true
                    }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(Palette.text3)
                }
            }
            if items.isEmpty {
                Text("暂无签到记录")
                    .font(.system(size: 13))
                    .foregroundColor(Palette.text2)
                    .padding(.vertical, 8)
            } else {
                VStack(spacing: 0) {
                    ForEach(items) { h in
                        historyRow(h)
                        if h.id != items.last?.id {
                            Hairline()
                        }
                    }
                }
            }
        }
        .card(padding: 16)
    }

    private func historyRow(_ h: HistoryItem) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Circle()
                .fill(StatusLook.color(h.status))
                .frame(width: 8, height: 8)
                .padding(.top, 6)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(h.topicName)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(Palette.text)
                        .lineLimit(1)
                    Text(h.accountName)
                        .font(.system(size: 11))
                        .foregroundColor(Palette.text3)
                        .lineLimit(1)
                }
                Text(h.message.isEmpty ? StatusLook.label(h.status) : h.message)
                    .font(.system(size: 12))
                    .foregroundColor(Palette.text2)
                    .lineLimit(1)
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 2) {
                Text(StatusLook.label(h.status))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(StatusLook.color(h.status))
                Text(shortTime(h.time))
                    .font(.system(size: 10))
                    .foregroundColor(Palette.text3)
            }
        }
        .padding(.vertical, 8)
    }
}
