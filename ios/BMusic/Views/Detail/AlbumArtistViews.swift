import SwiftUI

struct AlbumView: View {
    @Environment(AppModel.self) private var app
    @Environment(Router.self) private var router
    let id: Int64
    @State private var detail: Live<AlbumDetail>

    init(id: Int64) {
        self.id = id
        _detail = State(initialValue: Live { BMKit.album(id) })
    }

    var body: some View {
        let state = detail.value
        List {
            Group {
                if let state {
                    Section {
                        DetailHeader(cover: state.cover, title: state.name, subtitle: state.artists,
                                     detail: state.description,
                                     facts: [Format.date(milliseconds: state.published), state.company,
                                             state.size > 0 ? "\(state.size) 首" : ""].filter { !$0.isEmpty })
                            .listRowInsets(EdgeInsets())
                            .listRowSeparator(.hidden)
                        HStack(spacing: 10) {
                            PlayAllButton(songs: state.tracks) {
                                app.play(state.tracks)
                            }
                            Spacer()
                            if let artist = state.artistIds.first(where: { $0 > 0 }) {
                                Button {
                                    router.open(.artist(artist))
                                } label: {
                                    Icon(.singer, size: 18)
                                }
                                .buttonStyle(.pill)
                                .accessibilityLabel("查看歌手")
                            }
                            Button {
                                guard app.requireSignIn() else {
                                    return
                                }
                                BMKit.subscribeAlbum(id, on: !state.subscribed)
                                app.say(state.subscribed ? "已取消收藏" : "已收藏专辑")
                            } label: {
                                Icon(.bookmark, size: 18)
                                    .foregroundStyle(state.subscribed ? Color.brand : .secondary)
                            }
                            .buttonStyle(.pill)
                            Button {
                                router.open(.comments(CommentTarget(kind: .album, id: id, title: state.name)))
                            } label: {
                                LucideTitle(state.comments > 0 ? Format.count(Int64(state.comments)) : "评论",
                                            lucide: .comments, size: 17)
                                    .fixedSize()
                            }
                            .buttonStyle(.pill)
                        }
                        .font(.subheadline)
                        .listRowSeparator(.hidden)
                    }
                }
                if let state, !state.tracks.isEmpty {
                    ForEach(Array(state.tracks.enumerated()), id: \.offset) { index, song in
                        SongRow(song: song, index: index, showCover: false) {
                            app.play(state.tracks, at: index)
                        }
                    }
                } else {
                    LoadState(loading: state.map { $0.loading || !$0.loaded && $0.problem.isEmpty } ?? true,
                              problem: state?.problem ?? "") {
                        BMKit.openAlbum(id)
                    }
                    .listRowSeparator(.hidden)
                }
            }
            .listRowBackground(Color.clear)
        }
        .listStyle(.plain)
        .pageBackground()
        .navigationTitle(state?.name ?? "专辑")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await detail.follow()
        }
    }
}

struct ArtistView: View {
    enum Tab: String, CaseIterable {
        case songs = "热门歌曲"
        case albums = "专辑"
        case about = "简介"
    }

    @Environment(AppModel.self) private var app
    let id: Int64
    @State private var detail: Live<ArtistDetail>
    @State private var albums: Live<ArtistAlbums>
    @State private var tab: Tab = .songs

    init(id: Int64) {
        self.id = id
        _detail = State(initialValue: Live { BMKit.artist(id) })
        _albums = State(initialValue: Live { BMKit.artistAlbums(id) })
    }

    var body: some View {
        let state = detail.value
        List {
            Group {
                if let state {
                    Section {
                        header(state)
                            .listRowInsets(EdgeInsets())
                            .listRowSeparator(.hidden)
                        Picker("内容", selection: $tab) {
                            ForEach(Tab.allCases, id: \.self) { tab in
                                Text(tab.rawValue).tag(tab)
                            }
                        }
                        .pickerStyle(.segmented)
                        .listRowSeparator(.hidden)
                    }
                    switch tab {
                    case .songs: songs(state)
                    case .albums: albumList
                    case .about:
                        Text(state.brief.isEmpty ? "暂无简介" : state.brief)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .listRowSeparator(.hidden)
                    }
                } else {
                    LoadState(loading: true, problem: "")
                }
            }
            .listRowBackground(Color.clear)
        }
        .listStyle(.plain)
        .pageBackground()
        .navigationTitle(state?.name ?? "歌手")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await detail.follow()
        }
        .task(id: tab) {
            if tab == .albums {
                await albums.follow()
            }
        }
    }

    private func header(_ state: ArtistDetail) -> some View {
        ZStack(alignment: .bottomLeading) {
            CoverImage(url: state.cover.isEmpty ? state.avatar : state.cover, size: 800, corner: 0,
                       placeholder: .user)
                .frame(height: 240)
                .clipped()
            LinearGradient(colors: [.clear, .black.opacity(0.65)], startPoint: .center, endPoint: .bottom)
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(state.name)
                        .font(.title.weight(.bold))
                    Text([state.alias, state.identity].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.subheadline)
                        .opacity(0.85)
                        .lineLimit(1)
                    Text("单曲 \(state.songCount) · 专辑 \(state.albumCount) · MV \(state.mvCount)")
                        .font(.caption)
                        .opacity(0.8)
                }
                Spacer()
                Button {
                    guard app.requireSignIn() else {
                        return
                    }
                    BMKit.followArtist(id, on: !state.followed)
                } label: {
                    LucideTitle(state.followed ? "已关注" : "关注", lucide: state.followed ? .check : .plus)
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(state.followed ? .gray : .brand)
            }
            .foregroundStyle(.white)
            .padding()
        }
        .frame(height: 240)
    }

    @ViewBuilder private func songs(_ state: ArtistDetail) -> some View {
        if state.songs.isEmpty {
            LoadState(loading: state.loading || !state.loaded && state.problem.isEmpty, problem: state.problem) {
                BMKit.openArtist(id)
            }
            .listRowSeparator(.hidden)
        } else {
            HStack {
                PlayAllButton(songs: state.songs) {
                    app.play(state.songs)
                }
                Spacer()
            }
            .listRowSeparator(.hidden)
            ForEach(Array(state.songs.enumerated()), id: \.offset) { index, song in
                SongRow(song: song) {
                    app.play(state.songs, at: index)
                }
            }
        }
    }

    @ViewBuilder private var albumList: some View {
        if let list = albums.value, !list.albums.isEmpty {
            ForEach(list.albums) { album in
                NavigationLink(value: Route.album(album.id)) {
                    AlbumRow(album: album)
                }
            }
            MoreFooter(loading: list.loading, more: list.more, problem: list.problem) {
                BMKit.moreArtistAlbums(id)
            }
        } else {
            LoadState(loading: albums.value?.loading ?? true, problem: albums.value?.problem ?? "", empty: "暂无专辑")
                .listRowSeparator(.hidden)
        }
    }
}
