import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showAddSheet = false

    var body: some View {
        ZStack {
            Palette.bg.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 16) {
                    hero
                    if store.accounts.isEmpty {
                        emptyCard
                    } else {
                        checkinCard
                        if !store.runState.results.isEmpty {
                            runResultsCard
                        }
                        selectedCard
                    }
                    Color.clear.frame(height: 76)
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
            }
        }
        .sheet(isPresented: $showAddSheet) {
            AddAccountSheet()
        }
    }

    // MARK: - 顶部 Hero

    private var greetingText: String {
        let hour = Calendar.current.component(.hour, from: Date())
        let part: String
        switch hour {
        case 5..<11:
            part = "早上好"
        case 11..<13:
            part = "中午好"
        case 13..<18:
            part = "下午好"
        default:
            part = "晚上好"
        }
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 EEEE"
        return "\(part) · \(f.string(from: Date()))"
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("超话签到")
                        .font(.system(size: 26, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                    Text(greetingText)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white.opacity(0.86))
                }
                Spacer()
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 30))
                    .foregroundColor(.white.opacity(0.92))
            }
            accountStrip
        }
        .padding(18)
        .background(heroBackground)
    }

    private var heroBackground: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(Palette.brandGradient)
            Circle()
                .fill(Color.white.opacity(0.12))
                .frame(width: 160, height: 160)
                .offset(x: 120, y: -74)
        }
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    private var accountStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(store.accounts) { acc in
                    Button {
                        store.setActive(id: acc.id)
                    } label: {
                        accountChip(acc)
                    }
                    .buttonStyle(.plain)
                }
                Button {
                    showAddSheet = true
                } label: {
                    VStack(spacing: 4) {
                        ZStack {
                            Circle()
                                .fill(Color.white.opacity(0.22))
                                .frame(width: 40, height: 40)
                            Image(systemName: "plus")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.white)
                        }
                        Text("添加")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.white.opacity(0.9))
                    }
                }
                .buttonStyle(.plain)
            }
            .padding(.vertical, 2)
        }
    }

    private func accountChip(_ acc: Account) -> some View {
        let isActive = store.activeAccount?.id == acc.id
        return VStack(spacing: 4) {
            ZStack(alignment: .topTrailing) {
                ZStack {
                    Circle()
                        .fill(isActive ? Color.white : Color.white.opacity(0.22))
                        .frame(width: 40, height: 40)
                    Text(initial(acc.user.name))
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(isActive ? Color(hex: 0xFF7A00) : .white)
                }
                if acc.status == .expired {
                    Circle()
                        .fill(Color(hex: 0xF04438))
                        .frame(width: 10, height: 10)
                        .overlay(Circle().stroke(Color.white, lineWidth: 1.5))
                        .offset(x: 1, y: -1)
                }
            }
            Text(acc.user.name)
                .font(.system(size: 11, weight: isActive ? .semibold : .medium))
                .foregroundColor(.white.opacity(isActive ? 1 : 0.82))
                .lineLimit(1)
                .frame(maxWidth: 66)
        }
    }

    // MARK: - 一键签到卡片

    private var checkinCard: some View {
        let run = store.runState
        let active = store.activeAccount
        let selCount = active?.selected.count ?? 0
        let multi = store.accounts.filter { !$0.selected.isEmpty }.count > 1
        let totalTasks = store.accounts.reduce(0) { $0 + $1.selected.count }

        return VStack(spacing: 16) {
            checkinStatusRow(run: run, active: active, selCount: selCount)
            statsRow
            if let last = store.data.lastRun, store.runState.results.isEmpty {
                Text("上次签到：\(shortTime(last.time))（\(last.trigger == "auto" ? "自动" : "手动")）· 共处理 \(last.processed) 个")
                    .font(.system(size: 11))
                    .foregroundColor(Palette.text3)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            checkinButtons(run: run, selCount: selCount, multi: multi, totalTasks: totalTasks)
        }
        .card(padding: 18)
    }

    private func checkinStatusRow(run: RunState, active: Account?, selCount: Int) -> some View {
        HStack(spacing: 16) {
            progressRing
            VStack(alignment: .leading, spacing: 6) {
                if run.running {
                    Text(run.trigger == "auto" ? "自动签到现在进行中" : "正在签到")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(Palette.text)
                    Text(run.currentTopic.isEmpty ? "准备中…" : "正在签：\(run.currentTopic)")
                        .font(.system(size: 13))
                        .foregroundColor(Palette.text2)
                        .lineLimit(1)
                    if !run.currentAccount.isEmpty {
                        Text(run.currentAccount)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Palette.brand)
                            .lineLimit(1)
                    }
                } else {
                    Text("今日签到")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(Palette.text)
                    Text("\(active?.user.name ?? "未选择账号") · 已选 \(selCount) 个超话")
                        .font(.system(size: 13))
                        .foregroundColor(Palette.text2)
                        .lineLimit(1)
                    if active?.status == .expired {
                        Text("Cookie 已失效，请到「我的」重新添加")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Palette.fail)
                            .lineLimit(1)
                    }
                }
            }
            Spacer(minLength: 0)
        }
    }

    private func checkinButtons(run: RunState, selCount: Int, multi: Bool, totalTasks: Int) -> some View {
        VStack(spacing: 10) {
            Button {
                Task { await store.runCheckin(scope: .active) }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: run.running ? "arrow.triangle.2.circlepath" : "checkmark.circle.fill")
                    Text(primaryTitle(run: run, count: selCount))
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(run.running || selCount == 0)

            if multi {
                Button {
                    Task { await store.runCheckin(scope: .all) }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "square.stack.3d.up.fill")
                        Text("全部账号签到（\(totalTasks)）")
                    }
                }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(run.running)
            }
        }
    }

    private func primaryTitle(run: RunState, count: Int) -> String {
        if run.running {
            return "签到中 \(run.done)/\(run.total)"
        }
        if count == 0 {
            return "请先选择超话"
        }
        return "立即签到（\(count)）"
    }

    private var progressRing: some View {
        let run = store.runState
        let progress: Double = run.total > 0 ? Double(run.done) / Double(run.total) : 0
        let clamped: CGFloat = CGFloat(max(0.02, min(1.0, progress)))
        return ZStack {
            Circle()
                .stroke(Palette.ringTrack, lineWidth: 8)
                .frame(width: 62, height: 62)
            if run.running {
                Circle()
                    .trim(from: 0, to: clamped)
                    .stroke(Palette.brandGradient, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .frame(width: 62, height: 62)
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 0.3), value: run.done)
                Text("\(run.done)/\(run.total)")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(Palette.text)
            } else {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 26))
                    .foregroundColor(Palette.brand)
            }
        }
    }

    private var statsRow: some View {
        let v = statsValues()
        return HStack(spacing: 10) {
            statPill(title: "成功", value: v.success, color: Palette.ok)
            statPill(title: "已签到", value: v.already, color: Palette.warn)
            statPill(title: "失败", value: v.failed, color: Palette.fail)
        }
    }

    private func statPill(title: String, value: Int, color: Color) -> some View {
        VStack(spacing: 2) {
            Text("\(value)")
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundColor(color)
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(Palette.text2)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Palette.soft, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func statsValues() -> (success: Int, already: Int, failed: Int, total: Int) {
        let run = store.runState
        if !run.results.isEmpty {
            let s = run.results.filter { $0.status == "success" }.count
            let a = run.results.filter { $0.status == "already" }.count
            let f = run.results.filter { $0.status == "failed" || $0.status == "expired" }.count
            return (s, a, f, run.results.count)
        }
        if let last = store.data.lastRun {
            return (last.success, last.already, last.failed, last.processed)
        }
        return (0, 0, 0, 0)
    }

    // MARK: - 本次签到结果

    private var runResultsCard: some View {
        let results = Array(store.runState.results.reversed().prefix(40))
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(store.runState.running ? "本次签到 · 进行中" : "本次签到")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(Palette.text)
                Spacer()
                Text("\(store.runState.results.count) 条")
                    .font(.system(size: 12))
                    .foregroundColor(Palette.text3)
            }
            VStack(spacing: 0) {
                ForEach(results) { r in
                    resultRow(r)
                    if r.id != results.last?.id {
                        Hairline()
                    }
                }
            }
        }
        .card(padding: 16)
    }

    private func resultRow(_ r: RunResult) -> some View {
        HStack(spacing: 10) {
            Image(systemName: StatusLook.icon(r.status))
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(StatusLook.color(r.status))
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(r.topicName)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(Palette.text)
                        .lineLimit(1)
                    if store.accounts.count > 1 {
                        Text(r.accountName)
                            .font(.system(size: 11))
                            .foregroundColor(Palette.text3)
                            .lineLimit(1)
                    }
                }
                Text(r.message.isEmpty ? StatusLook.label(r.status) : r.message)
                    .font(.system(size: 12))
                    .foregroundColor(Palette.text2)
                    .lineLimit(2)
            }
            Spacer(minLength: 6)
            Text(StatusLook.label(r.status))
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(StatusLook.color(r.status))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(StatusLook.background(r.status), in: Capsule())
        }
        .padding(.vertical, 9)
    }

    // MARK: - 已选超话

    private var selectedCard: some View {
        let active = store.activeAccount
        let selectedIds = active?.selected ?? []
        let topics = (active?.topics ?? []).filter { selectedIds.contains($0.id) }

        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("已选超话")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(Palette.text)
                Spacer()
                Text("\(topics.count) 个")
                    .font(.system(size: 12))
                    .foregroundColor(Palette.text3)
            }
            if topics.isEmpty {
                Text("还没有勾选超话，去「超话」页选择要签到的超话。")
                    .font(.system(size: 13))
                    .foregroundColor(Palette.text2)
                    .padding(.top, 6)
            } else {
                VStack(spacing: 0) {
                    ForEach(topics) { t in
                        topicRow(t)
                        if t.id != topics.last?.id {
                            Hairline()
                        }
                    }
                }
            }
        }
        .card(padding: 16)
    }

    private func topicRow(_ t: Topic) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(t.name)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(Palette.text)
                        .lineLimit(1)
                    if !t.level.isEmpty {
                        Text("Lv.\(t.level)")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(Palette.warn)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Palette.infoBg, in: Capsule())
                    }
                }
                if !t.lastMessage.isEmpty {
                    Text(t.lastMessage)
                        .font(.system(size: 11))
                        .foregroundColor(Palette.text3)
                        .lineLimit(1)
                } else if t.signed {
                    Text("今日已签到")
                        .font(.system(size: 11))
                        .foregroundColor(Palette.text3)
                }
            }
            Spacer(minLength: 6)
            if t.lastStatus.isEmpty {
                Text(t.signed ? "已签到" : "待签到")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(t.signed ? Palette.ok : Palette.text2)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(t.signed ? Palette.okBg : Palette.soft, in: Capsule())
            } else {
                Text(StatusLook.label(t.lastStatus))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(StatusLook.color(t.lastStatus))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(StatusLook.background(t.lastStatus), in: Capsule())
            }
        }
        .padding(.vertical, 9)
    }

    // MARK: - 空状态

    private var emptyCard: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Palette.brandSoft)
                    .frame(width: 72, height: 72)
                Image(systemName: "person.badge.plus")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundColor(Palette.brand)
            }
            Text("还没有接入微博账号")
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(Palette.text)
            Text("添加你的微博账号后，就能获取关注的超话并自动签到，支持同时管理多个账号。")
                .font(.system(size: 13))
                .foregroundColor(Palette.text2)
                .multilineTextAlignment(.center)
            Button {
                showAddSheet = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus.circle.fill")
                    Text("添加微博账号")
                }
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .frame(maxWidth: .infinity)
        .card(padding: 22)
    }
}
