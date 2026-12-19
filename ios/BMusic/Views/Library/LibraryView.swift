import SwiftUI

struct LibraryView: View {
    @Environment(AppModel.self) private var app
    @Environment(Router.self) private var router
    @Environment(\.theme) private var theme
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        let hideCommunity = app.hideCommunity
        List {
            Section {
                if app.account.value?.restoring ?? false {
                    HStack {
                        Spacer()
                        ProgressView("正在恢复登录…")
                        Spacer()
                    }
                    .padding()
                } else {
                    AccountHeader(openAccount: {
                        router.open(.account)
                    })
                    .padding(.vertical, 4)
                    .accessibilityIdentifier("library.profile")
                }
            }
            .themedRow(theme)
            Section {
                ForEach(Place.library.filter { app.signedIn || !$0.needsAccount }, id: \.self) { place in
                    entry(place)
                }
            }
            .themedRow(theme)
            Section {
                if sizeClass != .regular {
                    entry(.podcast)
                }
                if !hideCommunity {
                    if app.signedIn {
                        entry(.messages, badge: app.counts.value?.unread ?? 0)
                    } else {
                        signInRow(.messages)
                    }
                    if sizeClass != .regular {
                        if app.signedIn {
                            entry(.follow)
                        } else {
                            signInRow(.follow)
                        }
                    }
                }
                if app.signedIn {
                    Button {
                        BMKit.roam()
                        app.say("漫游模式：根据你的口味连续播放")
                    } label: {
                        NavRow(icon: .orbit, title: "漫游")
                    }
                    .buttonStyle(.plain)
                }
                Button {
                    if app.requireSignIn() {
                        app.showingTogether = true
                    }
                } label: {
                    NavRow(icon: .headphones, title: "一起听", value: app.togetherActive ? "进行中" : "")
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("library.together")
                Button {
                    app.showingRecognizer = true
                } label: {
                    NavRow(icon: .mic, title: "听歌识曲")
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("library.recognize")
            }
            .themedRow(theme)
            if app.signedIn {
                playlists
            }
        }
        .themedList(theme)
        .navigationTitle("我的")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    router.open(.settings)
                } label: {
                    Icon(.settings, size: 21)
                }
                .accessibilityLabel("设置")
                .accessibilityIdentifier("settings")
            }
        }
        .refreshable {
            BMKit.refreshLibrary()
            try? await Task.sleep(for: .seconds(1))
        }
    }

    private func signInRow(_ place: Place) -> some View {
        Button {
            app.requireSignIn()
        } label: {
            NavRow(icon: place.icon, title: place.title)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("library.\(place.identifier)")
    }

    private func entry(_ place: Place, badge: Int = 0) -> some View {
        NavigationLink(value: route(place)) {
            NavRow(icon: place.icon, title: place.title, badge: badge)
        }
        .accessibilityIdentifier("library.\(place.identifier)")
    }

    private func route(_ place: Place) -> Route {
        switch place {
        case .liked: return .playlist(app.library.value?.liked ?? 0)
        case .downloads: return .downloads
        case .recent: return .recent
        case .collection: return .collection
        case .myPodcasts: return .myPodcasts
        case .local: return .local
        case .cloud: return .cloud
        case .messages: return .messages
        case .follow: return .follow
        case .podcast: return .podcasts
        default: return .settings
        }
    }

    @ViewBuilder private var playlists: some View {
        let library = app.library.value
        let created = (library?.created ?? []).filter { $0.id != library?.liked }
        Section {
            ForEach(created) { playlist in
                NavigationLink(value: Route.playlist(playlist.id)) {
                    PlaylistRow(name: playlist.name, cover: playlist.cover)
                }
                .swipeActions {
                    Button(role: .destructive) {
                        BMKit.deletePlaylist(playlist.id)
                    } label: {
                        Label("删除", lucide: .trash)
                    }
                }
            }
            Button {
                app.showingCreatePlaylist = true
            } label: {
                NavRow(icon: .plus, title: "新建歌单")
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("library.createPlaylist")
        } header: {
            Text("我创建的歌单")
        }
        .themedRow(theme)
        if let subscribed = library?.subscribed, !subscribed.isEmpty {
            Section("我收藏的歌单") {
                ForEach(subscribed) { playlist in
                    NavigationLink(value: Route.playlist(playlist.id)) {
                        PlaylistRow(name: playlist.name, cover: playlist.cover)
                    }
                }
            }
            .themedRow(theme)
        }
    }
}

struct PlaylistPicker: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let songs: [Song]

    var body: some View {
        NavigationStack {
            List {
                Group {
                    let library = app.library.value
                    ForEach(library?.created ?? []) { playlist in
                        Button {
                            BMKit.addSongs(songs.map { NSNumber(value: $0.id) }, toPlaylist: playlist.id)
                            app.say("已添加到“\(playlist.id == library?.liked ? "我喜欢的音乐" : playlist.name)”")
                            dismiss()
                        } label: {
                            PlaylistRow(name: playlist.id == library?.liked ? "我喜欢的音乐" : playlist.name,
                                        cover: playlist.cover)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .listRowBackground(Color.clear)
            }
            .listStyle(.plain)
            .pageBackground()
            .navigationTitle("添加到歌单")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
