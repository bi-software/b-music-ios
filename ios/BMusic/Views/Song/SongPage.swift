import SwiftUI

struct SongPage: View {
    @Environment(AppModel.self) private var app
    @Environment(Router.self) private var router
    @Environment(\.theme) private var theme
    let song: Song
    @State private var info: Live<SongInfoState>

    init(song: Song) {
        self.song = song
        let id = song.id
        _info = State(initialValue: Live { BMKit.songInfo(id) })
    }

    var body: some View {
        List {
            Section {
                HStack(alignment: .top, spacing: 16) {
                    CoverImage(url: song.cover, size: 400, corner: 10)
                        .frame(width: 112, height: 112)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(song.name)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(theme.textPrimary)
                        if !song.translation.isEmpty {
                            Text(song.translation)
                                .font(.subheadline)
                                .foregroundStyle(theme.textMuted)
                        }
                        Text(song.artists)
                            .font(.subheadline)
                            .foregroundStyle(theme.textSecondary)
                        if !song.album.isEmpty {
                            Text(song.album)
                                .font(.caption)
                                .foregroundStyle(theme.textMuted)
                        }
                        HStack(spacing: 10) {
                            Button {
                                app.play([song])
                            } label: {
                                HStack(spacing: 6) {
                                    Icon(.play, size: 16)
                                    Text("播放")
                                        .font(.subheadline.weight(.semibold))
                                        .lineLimit(1)
                                        .fixedSize()
                                }
                                .padding(.horizontal, 18)
                                .frame(minHeight: 38)
                                .background(Color.brand, in: Capsule())
                                .foregroundStyle(.white)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("song.play")
                            Button {
                                app.share(ShareTarget(kind: 0, id: song.id, title: song.name, cover: song.cover))
                            } label: {
                                Icon(.share, size: 17)
                            }
                            .buttonStyle(.pill)
                            .accessibilityLabel("分享")
                        }
                        .padding(.top, 4)
                    }
                }
                .listRowBackground(Color.clear)
            }
            Section {
                NavigationLink(value: Route.comments(CommentTarget(kind: .song, id: song.id, title: song.name))) {
                    NavRow(icon: .comments, title: "评论")
                }
                .themedRow(theme)
                if song.albumId > 0 {
                    NavigationLink(value: Route.album(song.albumId)) {
                        NavRow(icon: .album, title: "专辑", value: song.album)
                    }
                    .themedRow(theme)
                }
                ForEach(Array(zip(song.artistIds, song.artistNames)).filter { $0.0 > 0 }, id: \.0) { artist in
                    NavigationLink(value: Route.artist(artist.0)) {
                        NavRow(icon: .singer, title: "歌手", value: artist.1)
                    }
                    .themedRow(theme)
                }
                if song.mvId > 0 {
                    Button {
                        app.mv = song.mvId
                    } label: {
                        NavRow(icon: .video, title: "MV")
                    }
                    .buttonStyle(.plain)
                    .themedRow(theme)
                }
            }
            if let state = info.value {
                if !state.facts.isEmpty {
                    Section("音乐百科") {
                        ForEach(state.facts, id: \.title) { fact in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(fact.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(theme.textPrimary)
                                FlowTags(values: fact.values)
                            }
                            .padding(.vertical, 2)
                            .themedRow(theme)
                        }
                    }
                }
                if !state.similar.isEmpty {
                    Section("相似歌曲") {
                        ForEach(Array(state.similar.enumerated()), id: \.offset) { index, item in
                            SongRow(song: item) {
                                app.play(state.similar, at: index)
                            }
                            .themedRow(theme)
                        }
                    }
                }
                if !state.playlists.isEmpty {
                    Section("包含这首歌的歌单") {
                        ForEach(state.playlists) { playlist in
                            NavigationLink(value: Route.playlist(playlist.id)) {
                                PlaylistRow(name: playlist.name, cover: playlist.cover, caption: playlist.creator)
                            }
                            .themedRow(theme)
                        }
                    }
                }
                if state.facts.isEmpty && state.similar.isEmpty && state.playlists.isEmpty {
                    LoadState(loading: state.loading || !state.loaded, problem: state.problem,
                              empty: "暂无百科信息", retry: { BMKit.reloadSongInfo(song.id) })
                        .listRowBackground(Color.clear)
                }
            }
        }
        .themedList(theme)
        .navigationTitle("歌曲详情")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await info.follow()
        }
    }
}

private struct FlowTags: View {
    @Environment(\.theme) private var theme
    let values: [String]

    var body: some View {
        FlowLayout(spacing: 6) {
            ForEach(values, id: \.self) { value in
                Text(value)
                    .font(.caption)
                    .foregroundStyle(theme.textSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(theme.surfaceRaised, in: Capsule())
            }
        }
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var line: CGFloat = 0
        var widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > width {
                y += line + spacing
                x = 0
                line = 0
            }
            x += size.width + spacing
            widest = max(widest, x - spacing)
            line = max(line, size.height)
        }
        return CGSize(width: min(widest, width), height: y + line)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var line: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                y += line + spacing
                x = bounds.minX
                line = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            line = max(line, size.height)
        }
    }
}
