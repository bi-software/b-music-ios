import SwiftUI

struct PlaylistView: View {
    @Environment(AppModel.self) private var app
    @Environment(Router.self) private var router
    let id: Int64
    @State private var detail: Live<PlaylistDetail>
    @State private var filter = ""

    init(id: Int64) {
        self.id = id
        _detail = State(initialValue: Live { BMKit.playlist(id) })
    }

    var body: some View {
        let state = detail.value
        let liked = app.library.value?.liked == id
        let tracks = filtered(state?.tracks ?? [])
        List {
            Group {
                Section {
                    if let state {
                        DetailHeader(cover: state.cover, title: liked ? "我喜欢的音乐" : state.name,
                                     subtitle: state.creator.isEmpty ? "" : "by \(state.creator)",
                                     detail: state.description,
                                     facts: facts(state))
                            .listRowInsets(EdgeInsets())
                            .listRowSeparator(.hidden)
                        actions(state)
                            .listRowSeparator(.hidden)
                    }
                }
                if let state, !state.tracks.isEmpty {
                    ForEach(Array(tracks.enumerated()), id: \.offset) { index, song in
                        SongRow(song: song, index: index, showCover: true) {
                            app.play(tracks, at: index)
                        }
                        .swipeActions(edge: .trailing) {
                            if BMKit.ownsPlaylist(id) {
                                Button("移除", role: .destructive) {
                                    BMKit.removeSongs([NSNumber(value: song.id)], fromPlaylist: id)
                                }
                            }
                            Button("下一首") {
                                app.playNext([song])
                            }
                            .tint(.brand)
                        }
                    }
                    if filter.isEmpty && (state.more || state.fetching) {
                        MoreFooter(loading: state.fetching, more: state.more) {
                            BMKit.morePlaylist(id)
                        }
                    }
                } else {
                    LoadState(loading: state.map { $0.loading || !$0.loaded && $0.problem.isEmpty } ?? true,
                              problem: state?.problem ?? "", empty: "歌单里还没有歌曲") {
                        BMKit.openPlaylist(id)
                    }
                    .listRowSeparator(.hidden)
                }
            }
            .listRowBackground(Color.clear)
        }
        .listStyle(.plain)
        .pageBackground()
        .navigationTitle(liked ? "我喜欢的音乐" : (state?.name ?? "歌单"))
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $filter, placement: .automatic, prompt: "搜索歌单内歌曲")
        .refreshable {
            BMKit.openPlaylist(id)
            await detail.wait { $0.loaded && !$0.loading }
        }
        .task {
            await detail.follow()
        }
    }

    private func filtered(_ songs: [Song]) -> [Song] {
        let words = filter.trimmingCharacters(in: .whitespaces)
        guard !words.isEmpty else {
            return songs
        }
        return songs.filter {
            $0.name.localizedCaseInsensitiveContains(words) || $0.artists.localizedCaseInsensitiveContains(words)
                || $0.album.localizedCaseInsensitiveContains(words)
        }
    }

    private func facts(_ state: PlaylistDetail) -> [String] {
        var out: [String] = []
        if state.trackCount > 0 {
            out.append("\(state.trackCount) 首")
        }
        if state.plays > 0 {
            out.append("播放 \(Format.count(state.plays))")
        }
        if state.created > 0 {
            out.append(Format.date(milliseconds: state.created) + " 创建")
        }
        return out
    }

    @ViewBuilder private func actions(_ state: PlaylistDetail) -> some View {
        HStack(spacing: 10) {
            PlayAllButton(songs: state.tracks) {
                app.play(state.tracks)
            }
            Spacer()
            if !BMKit.ownsPlaylist(id) && state.loaded {
                let subscribed = BMKit.subscribesPlaylist(id)
                Button {
                    guard app.requireSignIn() else {
                        return
                    }
                    BMKit.subscribePlaylist(id, name: state.name, cover: state.cover, on: !subscribed)
                    app.say(subscribed ? "已取消收藏" : "已收藏歌单")
                } label: {
                    Icon(.bookmark, size: 18)
                        .foregroundStyle(subscribed ? Color.brand : .secondary)
                }
                .buttonStyle(.pill)
                .accessibilityLabel(subscribed ? "取消收藏" : "收藏歌单")
            }
            Button {
                router.open(.comments(CommentTarget(kind: .playlist, id: id, title: state.name)))
            } label: {
                LucideTitle(state.commentCount > 0 ? Format.count(Int64(state.commentCount)) : "评论",
                            lucide: .comments, size: 17)
                    .fixedSize()
            }
            .buttonStyle(.pill)
            .accessibilityLabel("评论")
            ShareLink(item: URL(string: "https://music.163.com/playlist?id=\(id)")!, subject: Text(state.name)) {
                Icon(.share, size: 18)
            }
            .buttonStyle(.pill)
        }
        .font(.subheadline)
    }
}

struct DetailHeader: View {
    let cover: String
    let title: String
    var subtitle: String = ""
    var detail: String = ""
    var facts: [String] = []
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 16) {
                CoverImage(url: cover, size: 400, corner: 14)
                    .frame(width: 132, height: 132)
                    .shadow(color: .black.opacity(0.18), radius: 10, y: 6)
                VStack(alignment: .leading, spacing: 8) {
                    Text(title)
                        .font(.title3.weight(.bold))
                        .lineLimit(3)
                    if !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    if !facts.isEmpty {
                        Text(facts.joined(separator: " · "))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
            }
            if !detail.isEmpty {
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(expanded ? nil : 2)
                    .onTapGesture {
                        withAnimation {
                            expanded.toggle()
                        }
                    }
            }
        }
        .padding()
    }
}
