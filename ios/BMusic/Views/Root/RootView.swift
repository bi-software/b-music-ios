import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.colorScheme) private var systemScheme

    var body: some View {
        @Bindable var app = app
        let store = app.theme
        let theme = store.theme
        Group {
            if sizeClass == .regular {
                SidebarRoot()
            } else {
                TabRoot()
            }
        }
        .fullScreenCover(isPresented: $app.showingPlayer) {
            NowPlayingView()
                .environment(\.theme, theme)
        }
        .modifier(MvCover(active: !app.showingPlayer))
        .modifier(AppSheets(active: !app.showingPlayer && app.mv == nil))
        .overlay(alignment: .top) {
            if let notice = app.notice {
                NoticeView(text: notice)
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.3), value: app.notice)
        .environment(\.theme, theme)
        .tint(theme.accent)
        .preferredColorScheme(store.followsSystem ? nil : theme.scheme)
        .onChange(of: systemScheme, initial: true) { _, scheme in
            store.systemScheme = scheme
        }
    }
}

struct AppSheets: ViewModifier {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    let active: Bool

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: flag(\.showingLogin)) {
                LoginView()
                    .environment(\.theme, theme)
            }
            .sheet(isPresented: flag(\.showingQueue)) {
                QueueView()
                    .environment(\.theme, theme)
            }
            .sheet(item: Binding(get: { active ? app.playlistPicker.map(PickedSongs.init) : nil },
                                 set: { app.playlistPicker = $0?.songs })) { picked in
                PlaylistPicker(songs: picked.songs)
                    .environment(\.theme, theme)
            }
            .sheet(item: Binding(get: { active ? app.sharing : nil }, set: { app.sharing = $0 })) { target in
                ShareSheet(target: target)
                    .environment(\.theme, theme)
            }
            .sheet(isPresented: flag(\.showingRecognizer)) {
                RecognizeView()
                    .environment(\.theme, theme)
            }
            .sheet(isPresented: flag(\.showingTogether)) {
                TogetherView()
                    .environment(\.theme, theme)
            }
            .sheet(isPresented: flag(\.showingCreatePlaylist)) {
                CreatePlaylistSheet()
                    .environment(\.theme, theme)
            }
    }

    private func flag(_ key: ReferenceWritableKeyPath<AppModel, Bool>) -> Binding<Bool> {
        Binding(get: { active && app[keyPath: key] }, set: { app[keyPath: key] = $0 })
    }
}

struct MvCover: ViewModifier {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    let active: Bool

    func body(content: Content) -> some View {
        content.fullScreenCover(item: Binding(get: { active ? app.mv.map(MvID.init) : nil },
                                              set: { app.mv = $0?.id })) { mv in
            MvView(id: mv.id)
                .environment(\.theme, theme)
        }
    }
}

private struct PickedSongs: Identifiable {
    var songs: [Song]
    var id: [Int64] { songs.map(\.id) }
}

private struct MvID: Identifiable {
    var id: Int64
}

struct TabRoot: View {
    @Environment(Router.self) private var router
    @Environment(\.theme) private var theme

    var body: some View {
        if #available(iOS 26.0, *) {
            GlassTabs()
        } else {
            @Bindable var router = router
            TabView(selection: $router.place) {
                ForEach(Place.tabs, id: \.self) { place in
                    PlaceStack(place: place)
                        .withPlayerBar()
                        .tabItem {
                            Label(place.tabTitle, lucide: place.icon)
                        }
                        .tag(place)
                }
            }
            .toolbarBackground(theme.toolbar, for: .tabBar)
        }
    }
}

@available(iOS 26.0, *)
private struct GlassTabs: View {
    @Environment(AppModel.self) private var app
    @Environment(Router.self) private var router

    var body: some View {
        @Bindable var router = router
        let tabs = TabView(selection: $router.place) {
            ForEach(Place.tabs, id: \.self) { place in
                Tab(value: place) {
                    PlaceStack(place: place)
                } label: {
                    Label(place.tabTitle, lucide: place.icon)
                }
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        if #available(iOS 26.1, *) {
            tabs.tabViewBottomAccessory(isEnabled: app.player.value?.song != nil && !app.chatting) {
                DockedAccessory()
            }
        } else {
            tabs.tabViewBottomAccessory {
                DockedAccessory()
            }
        }
    }
}

struct SidebarRoot: View {
    @Environment(AppModel.self) private var app
    @Environment(Router.self) private var router
    @State private var visibility = NavigationSplitViewVisibility.all
    @State private var keyboard = false

    var body: some View {
        let docked = app.barDocked
        let dockShown = docked && !app.chatting && !keyboard
        VStack(spacing: 0) {
            NavigationSplitView(columnVisibility: $visibility) {
                NavigationStack {
                    Sidebar()
                }
                .navigationSplitViewColumnWidth(min: 230, ideal: 260, max: 320)
            } detail: {
                PlaceStack(place: router.place)
                    .id(router.place)
                    .withPlayerBar(hidden: docked)
            }
            .navigationSplitViewStyle(.balanced)
            if dockShown {
                DockBar()
                    .transition(.move(edge: .bottom))
            }
        }
        .animation(.easeOut(duration: 0.25), value: dockShown)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { note in
            let frame = (note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect) ?? .zero
            keyboard = frame.height > 120
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            keyboard = false
        }
    }
}

private struct Sidebar: View {
    @Environment(AppModel.self) private var app
    @Environment(Router.self) private var router
    @Environment(\.theme) private var theme
    @AppStorage("sidebarCreatedFolded") private var createdFolded = false
    @AppStorage("sidebarSubscribedFolded") private var subscribedFolded = false

    var body: some View {
        let hideCommunity = app.hideCommunity
        List(selection: Binding<Place?>(get: { router.place }, set: { router.place = $0 ?? .recommend })) {
            AccountHeader(openAccount: {
                router.place = .mine
            })
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            Section {
                ForEach(Place.discover.filter { (app.signedIn || !$0.needsAccount) && !(hideCommunity && $0 == .follow) },
                        id: \.self) { place in
                    SidebarRow(place: place)
                }
                if app.signedIn {
                    Button {
                        BMKit.roam()
                        app.say("漫游模式：根据你的口味连续播放")
                    } label: {
                        SidebarLabel(title: "漫游", icon: .orbit)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("sidebar.roam")
                }
                SidebarRow(place: .search)
            }
            if app.signedIn {
                Section {
                    ForEach(Place.library, id: \.self) { place in
                        SidebarRow(place: place)
                    }
                    if !hideCommunity {
                        SidebarRow(place: .messages, badge: app.counts.value?.unread ?? 0)
                    }
                }
                if let library = app.library.value {
                    Section(isExpanded: Binding(get: { !createdFolded }, set: { createdFolded = !$0 })) {
                        ForEach(library.created.filter { $0.id != library.liked }) { playlist in
                            SidebarPlaylist(playlist: playlist)
                        }
                        Button {
                            app.showingCreatePlaylist = true
                        } label: {
                            SidebarLabel(title: "新建歌单", icon: .plus)
                        }
                        .buttonStyle(.plain)
                    } header: {
                        Text("我创建的歌单")
                    }
                    if !library.subscribed.isEmpty {
                        Section(isExpanded: Binding(get: { !subscribedFolded }, set: { subscribedFolded = !$0 })) {
                            ForEach(library.subscribed) { playlist in
                                SidebarPlaylist(playlist: playlist)
                            }
                        } header: {
                            Text("我收藏的歌单")
                        }
                    }
                }
            } else {
                Section {
                    SidebarRow(place: .mine)
                    SidebarRow(place: .local)
                    SidebarRow(place: .downloads)
                }
            }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .background(theme.sidebar)
        .navigationTitle("B Music")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    app.showingRecognizer = true
                } label: {
                    Icon(.mic, size: 20)
                }
                .accessibilityLabel("听歌识曲")
                Button {
                    router.place = .mine
                    router.setPath([.settings], for: .mine)
                } label: {
                    Icon(.settings, size: 20)
                }
                .accessibilityLabel("设置")
                .accessibilityIdentifier("sidebar.settings")
            }
        }
        .accessibilityIdentifier("sidebar")
    }
}

private struct SidebarLabel: View {
    @Environment(\.theme) private var theme
    let title: String
    let icon: Lucide
    var badge = 0

    var body: some View {
        HStack(spacing: 12) {
            Icon(icon, size: 19)
                .foregroundStyle(theme.textSecondary)
            Text(title)
                .font(.system(size: 15))
                .foregroundStyle(theme.textPrimary)
                .lineLimit(1)
            Spacer(minLength: 0)
            if badge > 0 {
                Text(badge > 99 ? "99+" : "\(badge)")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(theme.danger, in: Capsule())
            }
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
    }
}

private struct SidebarRow: View {
    let place: Place
    var badge = 0

    var body: some View {
        SidebarLabel(title: place.title, icon: place.icon, badge: badge)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("sidebar.\(place.identifier)")
            .tag(place)
    }
}

private struct SidebarPlaylist: View {
    @Environment(\.theme) private var theme
    let playlist: ShelfPlaylist

    var body: some View {
        HStack(spacing: 12) {
            CoverImage(url: playlist.cover, size: 64, corner: 5)
                .frame(width: 26, height: 26)
            Text(playlist.name)
                .font(.system(size: 15))
                .foregroundStyle(theme.textPrimary)
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
        .tag(Place.playlist(playlist.id))
    }
}

struct AccountHeader: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    var openAccount: () -> Void

    var body: some View {
        let account = app.account.value
        Button {
            if app.signedIn {
                openAccount()
            } else {
                app.showingLogin = true
            }
        } label: {
            HStack(spacing: 12) {
                AvatarImage(url: account?.avatar ?? "", size: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text(app.signedIn ? (account?.nickname ?? "") : "未登录")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(theme.textPrimary)
                        .lineLimit(1)
                    if app.signedIn, let label = account?.membershipLabel {
                        Text(label)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(theme.warning)
                    } else if !app.signedIn {
                        Text("登录同步歌单与红心")
                            .font(.system(size: 12))
                            .foregroundStyle(theme.textMuted)
                    }
                }
                Spacer(minLength: 0)
                Icon(.chevronRight, size: 16)
                    .foregroundStyle(theme.textFaint)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(app.signedIn ? "account" : "signIn")
    }
}

struct PlaceStack: View {
    @Environment(Router.self) private var router
    @Environment(AppModel.self) private var app
    let place: Place

    var body: some View {
        NavigationStack(path: Binding(get: { router.path(for: place) }, set: { router.setPath($0, for: place) })) {
            root
                .modifier(BarRoom())
                .navigationDestination(for: Route.self) { route in
                    RouteView(route: route)
                        .modifier(BarRoom(clear: !route.ownsBottom))
                }
        }
    }

    @ViewBuilder private var root: some View {
        switch place {
        case .recommend: HomeView()
        case .featured: DiscoverView()
        case .podcast: PodcastHomeView()
        case .follow: FollowView()
        case .search: SearchView()
        case .mine: LibraryView()
        case .liked:
            if let liked = app.library.value?.liked, liked > 0 {
                PlaylistView(id: liked)
            } else {
                SignInPage(title: "我喜欢的音乐")
            }
        case .downloads: DownloadsView()
        case .recent: RecentView()
        case .collection: CollectionView()
        case .myPodcasts: MyPodcastsView()
        case .local: LocalMusicView()
        case .cloud: CloudView()
        case .messages: MessagesView()
        case .playlist(let id): PlaylistView(id: id)
        }
    }
}

struct RouteView: View {
    let route: Route

    var body: some View {
        switch route {
        case .playlist(let id): PlaylistView(id: id)
        case .album(let id): AlbumView(id: id)
        case .artist(let id): ArtistView(id: id)
        case .daily: DailyView()
        case .radar: RadarView()
        case .recent: RecentView()
        case .comments(let target): CommentsView(target: target)
        case .settings: SettingsView()
        case .podcast(let id): PodcastView(id: id)
        case .podcasts: PodcastHomeView()
        case .podcastCategory(let id, let name): PodcastCategoryView(id: id, name: name)
        case .myPodcasts: MyPodcastsView()
        case .follow: FollowView()
        case .collection: CollectionView()
        case .cloud: CloudView()
        case .downloads: DownloadsView()
        case .local: LocalMusicView()
        case .messages: MessagesView()
        case .thread(let peer): ThreadView(peer: peer)
        case .user(let id): UserView(id: id)
        case .people(let id, let follows): PeopleView(userId: id, follows: follows)
        case .record(let id): RecordView(userId: id)
        case .account: AccountView()
        case .song(let song): SongPage(song: song)
        case .mv(let id): MvLauncher(id: id)
        }
    }
}

struct SignInPage: View {
    @Environment(\.theme) private var theme
    let title: String

    var body: some View {
        ScrollView {
            SignInPrompt()
                .padding()
        }
        .navigationTitle(title)
        .themedPage(theme)
    }
}

struct NoticeView: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Color(white: 0.92))
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Color.black.opacity(0.74), in: Capsule())
            .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
            .accessibilityIdentifier("notice")
    }
}

private struct PlayerBarHeightKey: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

extension EnvironmentValues {
    var playerBarHeight: CGFloat {
        get { self[PlayerBarHeightKey.self] }
        set { self[PlayerBarHeightKey.self] = newValue }
    }
}

private struct WithPlayerBar: ViewModifier {
    @Environment(AppModel.self) private var app
    let hidden: Bool
    @State private var height: CGFloat = 0

    func body(content: Content) -> some View {
        if hidden {
            content
        } else {
            content
                .environment(\.playerBarHeight, height)
                .overlay(alignment: .bottom) {
                    ZStack {
                        if !app.chatting {
                            PlayerBar()
                                .onGeometryChange(for: CGFloat.self) { proxy in
                                    proxy.size.height
                                } action: { value in
                                    height = value
                                }
                                .transition(.move(edge: .bottom).combined(with: .opacity))
                        }
                    }
                    .animation(.easeOut(duration: 0.25), value: app.chatting)
                }
        }
    }
}

private struct BarRoom: ViewModifier {
    @Environment(\.playerBarHeight) private var height
    var clear = true

    func body(content: Content) -> some View {
        if clear && height > 0 {
            content.safeAreaPadding(.bottom, height)
        } else {
            content
        }
    }
}

extension View {
    func withPlayerBar(hidden: Bool = false) -> some View {
        modifier(WithPlayerBar(hidden: hidden))
    }
}
