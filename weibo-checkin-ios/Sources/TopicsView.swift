import SwiftUI

struct TopicsView: View {
    @EnvironmentObject private var store: AppStore
    @State private var keyword = ""
    @State private var showAddSheet = false

    private var active: Account? { store.activeAccount }

    private var allTopics: [Topic] { active?.topics ?? [] }

    private var selectedSet: Set<String> { Set(active?.selected ?? []) }

    private var visibleTopics: [Topic] {
        let k = keyword.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if k.isEmpty {
            return allTopics
        }
        return allTopics.filter { $0.name.lowercased().contains(k) }
    }

    var body: some View {
        ZStack {
            Palette.bg.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 14) {
                    header
                    if let acc = active {
                        searchBar
                        toolbarRow(account: acc)
                        if allTopics.isEmpty {
                            noTopicsCard(account: acc)
                        } else if visibleTopics.isEmpty {
                            noMatchCard
                        } else {
                            topicList
                        }
                    } else {
                        noAccountCard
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

    // MARK: - 顶部

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text("超话")
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .foregroundColor(Palette.text)
                if let acc = active {
                    Text("\(acc.user.name) · 已选 \(acc.selected.count) 个")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(Palette.text2)
                        .lineLimit(1)
                } else {
                    Text("尚未接入账号")
                        .font(.system(size: 13))
                        .foregroundColor(Palette.text2)
                }
            }
            Spacer()
            if !store.accounts.isEmpty {
                accountMenu
            }
        }
        .padding(.horizontal, 4)
    }

    private var accountMenu: some View {
        Menu {
            ForEach(store.accounts) { acc in
                Button {
                    store.setActive(id: acc.id)
                } label: {
                    if acc.id == store.activeAccount?.id {
                        Label("\(acc.user.name)（\(acc.selected.count)）", systemImage: "checkmark.circle.fill")
                    } else {
                        Label("\(acc.user.name)（\(acc.selected.count)）", systemImage: "circle")
                    }
                }
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "person.2.fill")
                    .font(.system(size: 12, weight: .semibold))
                Text("切换账号")
                    .font(.system(size: 13, weight: .semibold))
            }
            .foregroundColor(Palette.brand)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Palette.brandSoft, in: Capsule())
        }
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(Palette.text3)
            TextField("搜索超话", text: $keyword)
                .font(.system(size: 15))
                .foregroundColor(Palette.text)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            if !keyword.isEmpty {
                Button {
                    keyword = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(Palette.text3)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func toolbarRow(account: Account) -> some View {
        HStack(spacing: 8) {
            Text("已选 \(selectedSet.count) / \(allTopics.count)")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Palette.text2)
            Spacer()
            Button {
                selectAllVisible(account: account)
            } label: {
                Text("全选")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Palette.brand)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(Palette.brandSoft, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(visibleTopics.isEmpty)

            Button {
                store.setSelection(accountId: account.id, ids: [])
            } label: {
                Text("清空")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Palette.text2)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(Palette.soft, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(selectedSet.isEmpty)

            Button {
                refresh(accountId: account.id)
            } label: {
                Group {
                    if store.busyAccountId == account.id {
                        ProgressView()
                            .controlSize(.small)
                            .tint(Palette.brand)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(Palette.brand)
                    }
                }
                .frame(width: 32, height: 32)
                .background(Palette.brandSoft, in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(store.busyAccountId == account.id)
        }
        .padding(.horizontal, 2)
    }

    private func selectAllVisible(account: Account) {
        var ids = account.selected
        ids.append(contentsOf: visibleTopics.map { $0.id })
        store.setSelection(accountId: account.id, ids: ids)
    }

    private func refresh(accountId: String) {
        Task { @MainActor in
            do {
                let count = try await store.refreshTopics(accountId: accountId)
                store.showToast("已同步 \(count) 个超话")
            } catch {
                store.showToast(error.localizedDescription)
            }
        }
    }

    // MARK: - 列表

    private var topicList: some View {
        let topics = visibleTopics
        return VStack(spacing: 0) {
            ForEach(topics) { t in
                topicRow(t)
                if t.id != topics.last?.id {
                    Hairline()
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 4)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: Color(hex: 0xC86E1E, alpha: 0.07), radius: 12, x: 0, y: 6)
    }

    private func topicRow(_ t: Topic) -> some View {
        let isSelected = selectedSet.contains(t.id)
        return Button {
            guard let acc = active else { return }
            store.toggleSelection(accountId: acc.id, topicId: t.id)
        } label: {
            HStack(spacing: 11) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundColor(isSelected ? Palette.brand : Palette.checkBorder)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(t.name)
                            .font(.system(size: 15, weight: .semibold))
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
                        if t.signed {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 12))
                                .foregroundColor(Palette.ok)
                        }
                    }
                    Text(t.lastMessage.isEmpty ? (t.signed ? "今天已签到" : "勾选后自动签到") : t.lastMessage)
                        .font(.system(size: 11))
                        .foregroundColor(Palette.text3)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - 空状态

    private var noAccountCard: some View {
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
            Text("添加账号后，就能在这里选择要签到的超话。")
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

    private func noTopicsCard(account: Account) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "number.circle")
                .font(.system(size: 34, weight: .semibold))
                .foregroundColor(Palette.text3)
            Text("还没有超话数据")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(Palette.text)
            Text("点击下方按钮，获取这个账号关注的超话列表。")
                .font(.system(size: 13))
                .foregroundColor(Palette.text2)
                .multilineTextAlignment(.center)
            Button {
                refresh(accountId: account.id)
            } label: {
                HStack(spacing: 6) {
                    if store.busyAccountId == account.id {
                        ProgressView()
                            .controlSize(.small)
                            .tint(.white)
                    }
                    Text(store.busyAccountId == account.id ? "获取中…" : "获取超话列表")
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(store.busyAccountId == account.id)
        }
        .frame(maxWidth: .infinity)
        .card(padding: 22)
    }

    private var noMatchCard: some View {
        Text("没有找到匹配「\(keyword)」的超话")
            .font(.system(size: 13))
            .foregroundColor(Palette.text2)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 26)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}
