import SwiftUI

struct UserView: View {
    @Environment(AppModel.self) private var app
    @Environment(Router.self) private var router
    @Environment(\.theme) private var theme
    let id: Int64
    @State private var user: Live<UserDetail>
    @State private var playlists: Live<UserPlaylists>
    @State private var tab = 0

    init(id: Int64) {
        self.id = id
        _user = State(initialValue: Live { BMKit.user(id) })
        _playlists = State(initialValue: Live { BMKit.userPlaylists(id) })
    }

    var body: some View {
        List {
            if let detail = user.value, detail.loaded {
                UserHeader(detail: detail, mine: detail.id == app.account.value?.userId)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                Section {
                    NavigationLink(value: Route.record(id)) {
                        NavRow(icon: .trendingUp, title: "听歌排行",
                               value: detail.listened > 0 ? "累计听歌 \(detail.listened) 首" : "")
                    }
                    .themedRow(theme)
                    if detail.artistId > 0 {
                        NavigationLink(value: Route.artist(detail.artistId)) {
                            NavRow(icon: .singer, title: "歌手主页")
                        }
                        .themedRow(theme)
                    }
                }
                if let lists = playlists.value {
                    Section {
                        Chips(options: [(0, "创建的歌单 \(lists.created.count)"), (1, "收藏的歌单 \(lists.collected.count)")],
                              selection: $tab, identifier: "user.playlists")
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                        ForEach(tab == 0 ? lists.created : lists.collected) { playlist in
                            NavigationLink(value: Route.playlist(playlist.id)) {
                                PlaylistRow(name: playlist.name, cover: playlist.cover,
                                            caption: "\(playlist.tracks) 首 · \(Format.count(playlist.plays)) 次播放")
                            }
                            .themedRow(theme)
                        }
                        MoreFooter(loading: lists.loading, more: lists.more, problem: lists.problem) {
                            BMKit.moreUserPlaylists(id)
                        }
                        .listRowBackground(Color.clear)
                    }
                }
            } else {
                LoadState(loading: user.value?.problem.isEmpty ?? true, problem: user.value?.problem ?? "",
                          retry: { BMKit.openUser(id) })
                    .listRowBackground(Color.clear)
            }
        }
        .themedList(theme)
        .navigationTitle(user.value?.nickname ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            BMKit.openUser(id)
            await withTaskGroup(of: Void.self) { group in
                group.addTask { await user.follow() }
                group.addTask { await playlists.follow() }
            }
        }
    }
}

private struct UserHeader: View {
    @Environment(AppModel.self) private var app
    @Environment(Router.self) private var router
    @Environment(\.theme) private var theme
    let detail: UserDetail
    let mine: Bool

    var body: some View {
        VStack(spacing: 12) {
            AvatarImage(url: detail.avatar, size: 92)
                .overlay(Circle().stroke(.white.opacity(0.6), lineWidth: 2))
            HStack(spacing: 6) {
                Text(detail.nickname)
                    .font(.title2.weight(.bold))
                if detail.gender == 1 {
                    Icon(.mars, size: 16).foregroundStyle(.blue)
                } else if detail.gender == 2 {
                    Icon(.venus, size: 16).foregroundStyle(.pink)
                }
                if detail.level > 0 {
                    Badge(text: "Lv.\(detail.level)", color: theme.textMuted)
                }
            }
            .foregroundStyle(theme.textPrimary)
            if !detail.signature.isEmpty {
                Text(detail.signature)
                    .font(.footnote)
                    .foregroundStyle(theme.textMuted)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
            }
            HStack(spacing: 28) {
                Button {
                    router.open(.people(detail.id, follows: true))
                } label: {
                    count(detail.follows, "关注")
                }
                Button {
                    router.open(.people(detail.id, follows: false))
                } label: {
                    count(detail.fans, "粉丝")
                }
                count(detail.playlistCount, "歌单")
            }
            .buttonStyle(.plain)
            if mine {
                Button {
                    router.open(.account)
                } label: {
                    Label("编辑资料", lucide: .userPen)
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.pill)
            } else if app.signedIn {
                HStack(spacing: 12) {
                    Button {
                        BMKit.followUser(detail.id, on: !detail.followed)
                    } label: {
                        LucideTitle(detail.followed ? "已关注" : "关注", lucide: detail.followed ? .userCheck : .userPlus)
                            .font(.subheadline.weight(.semibold))
                            .frame(minWidth: 90)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(detail.followed ? theme.surfaceRaised : theme.accent)
                    .foregroundStyle(detail.followed ? theme.textSecondary : theme.onAccent)
                    .accessibilityIdentifier("user.follow")
                    Button {
                        router.open(.thread(MessagePeer(id: detail.id, nickname: detail.nickname, avatar: detail.avatar)))
                    } label: {
                        Label("私信", lucide: .mail)
                            .font(.subheadline.weight(.semibold))
                            .frame(minWidth: 90)
                    }
                    .buttonStyle(.pill)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 70)
        .padding(.bottom, 18)
        .padding(.horizontal, 20)
        .background(alignment: .top) {
            ZStack(alignment: .bottom) {
                CoverImage(url: detail.background.isEmpty ? detail.avatar : detail.background, size: 800, corner: 0)
                    .frame(height: 150)
                    .blur(radius: detail.background.isEmpty ? 30 : 0)
                LinearGradient(colors: [.clear, theme.panel], startPoint: .top, endPoint: .bottom)
                    .frame(height: 80)
            }
            .frame(height: 150)
            .clipped()
        }
    }

    private func count(_ value: Int, _ title: String) -> some View {
        VStack(spacing: 2) {
            Text(Format.count(Int64(value)))
                .font(.headline)
                .foregroundStyle(theme.textPrimary)
            Text(title)
                .font(.caption)
                .foregroundStyle(theme.textMuted)
        }
    }
}

struct PeopleView: View {
    @Environment(\.theme) private var theme
    let userId: Int64
    let follows: Bool
    @State private var people: Live<PeopleState>

    init(userId: Int64, follows: Bool) {
        self.userId = userId
        self.follows = follows
        _people = State(initialValue: Live { follows ? BMKit.userFollows(userId) : BMKit.userFans(userId) })
    }

    var body: some View {
        List {
            if let state = people.value {
                ForEach(state.items) { person in
                    NavigationLink(value: Route.user(person.id)) {
                        HStack(spacing: 12) {
                            AvatarImage(url: person.avatar, size: 44)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(person.nickname)
                                    .foregroundStyle(theme.textPrimary)
                                if !person.signature.isEmpty {
                                    Text(person.signature)
                                        .font(.caption)
                                        .foregroundStyle(theme.textMuted)
                                        .lineLimit(1)
                                }
                            }
                        }
                    }
                    .themedRow(theme)
                }
                if state.items.isEmpty {
                    LoadState(loading: state.loading || state.more, problem: state.problem,
                              empty: follows ? "还没有关注任何人" : "还没有粉丝")
                        .listRowBackground(Color.clear)
                } else {
                    MoreFooter(loading: state.loading, more: state.more, problem: state.problem) {
                        if follows {
                            BMKit.moreUserFollows(userId)
                        } else {
                            BMKit.moreUserFans(userId)
                        }
                    }
                    .listRowBackground(Color.clear)
                }
            }
        }
        .themedList(theme)
        .navigationTitle(follows ? "关注" : "粉丝")
        .task {
            await people.follow()
        }
    }
}

struct RecordView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    let userId: Int64
    @State private var week = true
    @State private var weekly: Live<RecordState>
    @State private var all: Live<RecordState>

    init(userId: Int64) {
        self.userId = userId
        _weekly = State(initialValue: Live { BMKit.userRecord(userId, week: true) })
        _all = State(initialValue: Live { BMKit.userRecord(userId, week: false) })
    }

    var body: some View {
        let state = (week ? weekly : all).value
        List {
            Chips(options: [(true, "最近一周"), (false, "所有时间")], selection: $week, identifier: "record")
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            if let state {
                let top = max(1, state.counts.first ?? 1)
                ForEach(Array(state.songs.enumerated()), id: \.offset) { index, song in
                    SongRow(song: song, index: index + 1) {
                        app.play(state.songs, at: index)
                    }
                    .background(alignment: .leading) {
                        if index < state.counts.count {
                            GeometryReader { proxy in
                                theme.accentSoft
                                    .frame(width: proxy.size.width * CGFloat(state.counts[index]) / CGFloat(top))
                                    .opacity(0.5)
                            }
                        }
                    }
                    .themedRow(theme)
                }
                if state.songs.isEmpty {
                    LoadState(loading: state.loading || !state.loaded, problem: state.problem,
                              empty: "暂无听歌记录（对方可能设置了隐私）",
                              retry: { BMKit.reloadUserRecord(userId, week: week) })
                        .listRowBackground(Color.clear)
                }
            }
        }
        .themedList(theme)
        .navigationTitle("听歌排行")
        .task(id: week) {
            BMKit.reloadUserRecord(userId, week: week)
        }
        .task {
            await withTaskGroup(of: Void.self) { group in
                group.addTask { await weekly.follow() }
                group.addTask { await all.follow() }
            }
        }
    }
}

struct AccountView: View {
    @Environment(AppModel.self) private var app
    @Environment(Router.self) private var router
    @Environment(\.theme) private var theme
    @State private var checkin = Live<CheckinState>(BMKit.checkin)
    @State private var editing = false
    @State private var confirmingSignOut = false

    var body: some View {
        let account = app.account.value
        List {
            if let account, app.signedIn {
                Section {
                    Button {
                        router.open(.user(account.userId))
                    } label: {
                        HStack(spacing: 14) {
                            AvatarImage(url: account.avatar, size: 60)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(account.nickname)
                                    .font(.title3.weight(.bold))
                                    .foregroundStyle(theme.textPrimary)
                                HStack(spacing: 6) {
                                    if let label = account.membershipLabel {
                                        Badge(text: label, color: theme.warning)
                                    }
                                    if let state = checkin.value, state.levelLoaded {
                                        Badge(text: "Lv.\(state.level)", color: theme.textMuted)
                                    }
                                }
                                if account.membershipExpire > 0 {
                                    Text("会员到期：\(Format.date(milliseconds: account.membershipExpire))")
                                        .font(.caption)
                                        .foregroundStyle(theme.textMuted)
                                }
                            }
                            Spacer()
                            Icon(.chevronRight, size: 16)
                                .foregroundStyle(theme.textFaint)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .themedRow(theme)
                }
                if let state = checkin.value {
                    CheckinSection(state: state)
                }
                Section {
                    Button {
                        editing = true
                    } label: {
                        NavRow(icon: .userPen, title: "编辑资料")
                    }
                    .buttonStyle(.plain)
                    .themedRow(theme)
                    Button {
                        BMKit.refreshMembership()
                        BMKit.refreshCheckin(true)
                    } label: {
                        NavRow(icon: .refresh, title: "刷新会员与等级")
                    }
                    .buttonStyle(.plain)
                    .themedRow(theme)
                }
                Section {
                    Button(role: .destructive) {
                        confirmingSignOut = true
                    } label: {
                        HStack(spacing: 14) {
                            Icon(.logOut, size: 20)
                            Text("退出登录")
                        }
                    }
                    .themedRow(theme)
                    .accessibilityIdentifier("account.signOut")
                }
            } else {
                SignInPrompt()
                    .listRowBackground(Color.clear)
            }
        }
        .themedList(theme)
        .navigationTitle("账号")
        .confirmationDialog("退出登录？", isPresented: $confirmingSignOut, titleVisibility: .visible) {
            Button("退出登录", role: .destructive) {
                BMKit.signOut()
            }
        }
        .sheet(isPresented: $editing) {
            ProfileEditor()
        }
        .task {
            BMKit.refreshCheckin(false)
            await checkin.follow(every: .milliseconds(300))
        }
    }
}

private struct CheckinSection: View {
    @Environment(\.theme) private var theme
    let state: CheckinState

    var body: some View {
        Section("签到") {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("每日签到")
                        .foregroundStyle(theme.textPrimary)
                    Text(state.streak > 0 ? "已连续签到 \(state.streak) 天" : "签到领云贝")
                        .font(.caption)
                        .foregroundStyle(theme.textMuted)
                }
                Spacer()
                Button(state.signedToday ? "已签到" : "签到") {
                    BMKit.checkinSign()
                }
                .buttonStyle(.borderedProminent)
                .disabled(state.signedToday || state.signing || !state.loaded)
                .accessibilityIdentifier("checkin.sign")
            }
            .themedRow(theme)
            if !state.milestones.isEmpty {
                HStack(spacing: 6) {
                    ForEach(state.milestones, id: \.day) { milestone in
                        VStack(spacing: 3) {
                            Icon(milestone.claimed ? .checkCircle : .gift, size: 18)
                                .foregroundStyle(milestone.claimed || state.streak >= milestone.day ? theme.accent
                                                                                                 : theme.textFaint)
                            Text("\(milestone.day) 天")
                                .font(.caption2)
                                .foregroundStyle(theme.textMuted)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .themedRow(theme)
            }
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("音乐人签到")
                        .foregroundStyle(theme.textPrimary)
                    if !state.musicText.isEmpty {
                        Text(state.musicText)
                            .font(.caption)
                            .foregroundStyle(theme.textMuted)
                    }
                }
                Spacer()
                Button(state.musicSignedToday ? "已签到" : "签到") {
                    BMKit.checkinMusicSign()
                }
                .buttonStyle(.pill)
                .disabled(state.musicSignedToday || state.musicSigning || !state.musicLoaded)
            }
            .themedRow(theme)
            if !state.musicDays.isEmpty {
                HStack(spacing: 4) {
                    ForEach(Array(state.musicDays.enumerated()), id: \.offset) { _, day in
                        VStack(spacing: 3) {
                            Circle()
                                .fill(day.done ? theme.accent : theme.surfaceSunken)
                                .overlay(Circle().stroke(day.today ? theme.accent : .clear, lineWidth: 1.5))
                                .frame(width: 14, height: 14)
                            Text(day.label)
                                .font(.caption2)
                                .foregroundStyle(day.today ? theme.accent : theme.textMuted)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .themedRow(theme)
            }
            if state.levelLoaded {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("等级 Lv.\(state.level)")
                            .foregroundStyle(theme.textPrimary)
                        Spacer()
                        if state.levelFull {
                            Text("已满级")
                                .font(.caption)
                                .foregroundStyle(theme.textMuted)
                        }
                    }
                    ProgressView(value: min(1, max(0, state.progress)))
                    if !state.levelFull {
                        Text("距下一级：听歌 \(state.nowPlay)/\(state.nextPlay) 首，登录 \(state.nowLogin)/\(state.nextLogin) 天")
                            .font(.caption)
                            .foregroundStyle(theme.textMuted)
                    }
                }
                .themedRow(theme)
            }
            Toggle(isOn: Binding(get: { state.auto }, set: { BMKit.setAutoCheckin($0) })) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("自动签到")
                    Text("每天启动时自动完成两项签到")
                        .font(.caption)
                        .foregroundStyle(theme.textMuted)
                }
            }
            .themedRow(theme)
        }
    }
}

private struct ProfileEditor: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @State private var detail: Live<UserDetail>
    @State private var regions = Live<RegionsState>(BMKit.regions)
    @State private var nickname = ""
    @State private var signature = ""
    @State private var gender = 0
    @State private var birthday = Date(timeIntervalSince1970: 946_684_800)
    @State private var province = 0
    @State private var city = 0
    @State private var filled = false
    @State private var saving = false

    init() {
        let id = AppModel.shared.account.value?.userId ?? 0
        _detail = State(initialValue: Live { BMKit.user(id) })
    }

    var body: some View {
        let provinces = regions.value?.provinces ?? []
        let cities = provinces.first { $0.id == province }?.cities ?? []
        NavigationStack {
            Form {
                Section("昵称") {
                    TextField("昵称", text: $nickname)
                }
                .themedRow(theme)
                Section("签名") {
                    TextField("介绍一下自己", text: $signature, axis: .vertical)
                        .lineLimit(2...5)
                }
                .themedRow(theme)
                Section {
                    Picker("性别", selection: $gender) {
                        Text("保密").tag(0)
                        Text("男").tag(1)
                        Text("女").tag(2)
                    }
                    DatePicker("生日", selection: $birthday, in: ...Date(), displayedComponents: .date)
                    Picker("省份", selection: $province) {
                        Text("未设置").tag(0)
                        ForEach(provinces) { item in
                            Text(item.name).tag(item.id)
                        }
                    }
                    if !cities.isEmpty {
                        Picker("城市", selection: $city) {
                            ForEach(cities) { item in
                                Text(item.name).tag(item.id)
                            }
                        }
                    }
                }
                .themedRow(theme)
            }
            .themedList(theme)
            .navigationTitle("编辑资料")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if saving {
                        ProgressView()
                    } else {
                        Button("保存") {
                            saving = true
                            BMKit.saveProfileNickname(nickname, signature: signature, gender: gender,
                                                      birthday: Int64(birthday.timeIntervalSince1970 * 1000),
                                                      province: province, city: city)
                        }
                        .disabled(nickname.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
            .onChange(of: province) { _, value in
                let list = provinces.first { $0.id == value }?.cities ?? []
                if !list.contains(where: { $0.id == city }) {
                    city = list.first?.id ?? 0
                }
            }
        }
        .task {
            if let id = app.account.value?.userId {
                BMKit.openUser(id)
            }
            await withTaskGroup(of: Void.self) { group in
                group.addTask { await detail.follow() }
                group.addTask { await regions.follow(every: .milliseconds(300)) }
                group.addTask { await watchSaving() }
            }
        }
        .onChange(of: detail.value?.loaded ?? false, initial: true) { _, loaded in
            guard loaded, !filled, let value = detail.value else {
                return
            }
            filled = true
            nickname = value.nickname
            signature = value.signature
            gender = value.gender
            if value.birthday > 0 {
                birthday = Date(timeIntervalSince1970: Double(value.birthday) / 1000)
            }
            province = value.province
            city = value.city
        }
    }

    private func watchSaving() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(250))
            if saving && !BMKit.savingProfile() {
                saving = false
                dismiss()
                return
            }
        }
    }
}
