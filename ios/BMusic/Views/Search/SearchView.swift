import SwiftUI

struct SearchView: View {
    @Environment(AppModel.self) private var app
    @Environment(Router.self) private var router
    @State private var text = ""
    @State private var submitted = ""
    @State private var hot = Live<SearchHot>(BMKit.searchHot)
    @State private var suggest = Live<SearchSuggest>(BMKit.searchSuggest)
    @State private var link = Live<ResolvedLink>(BMKit.resolvedLink)
    @State private var awaitingLink = 0

    var body: some View {
        Group {
            if !submitted.isEmpty {
                SearchResults(query: submitted)
                    .id(submitted)
            } else if !text.isEmpty {
                suggestions
            } else {
                hotList
            }
        }
        .navigationTitle("搜索")
        .pageBackground()
        .rootToolbar()
        .searchable(text: $text, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: hot.value?.hintWord.isEmpty == false ? hot.value!.hintWord : "歌曲、歌手、专辑、歌单")
        .onSubmit(of: .search) {
            submit(text)
        }
        .onChange(of: text) { _, value in
            if value != submitted {
                submitted = ""
            }
            BMKit.suggest(value)
        }
        .task {
            await hot.follow(every: .milliseconds(500))
        }
        .task {
            await suggest.follow()
        }
        .task {
            await link.follow(every: .milliseconds(200))
        }
        .onChange(of: link.value) { _, value in
            guard let value, awaitingLink > 0, value.serial == awaitingLink, !value.pending else {
                return
            }
            awaitingLink = 0
            open(value)
        }
    }

    private func looksLikeLink(_ words: String) -> Bool {
        let lower = words.lowercased()
        return lower.contains("163.com") || lower.contains("163cn.tv") || lower.hasPrefix("http")
    }

    private func open(_ value: ResolvedLink) {
        switch value.kind {
        case "song":
            if let song = value.song {
                router.open(.song(song))
            }
        case "playlist": router.open(.playlist(value.id))
        case "album": router.open(.album(value.id))
        case "artist": router.open(.artist(value.id))
        case "user": router.open(.user(value.id))
        case "mv": app.mv = value.id
        default: app.say("没能识别这个链接")
        }
    }

    private func submit(_ words: String) {
        var query = words.trimmingCharacters(in: .whitespacesAndNewlines)
        if query.isEmpty, let hint = hot.value?.hintQuery, !hint.isEmpty {
            query = hint
        }
        guard !query.isEmpty else {
            return
        }
        if looksLikeLink(query) {
            BMKit.resolveLink(query)
            awaitingLink = (link.value?.serial ?? 0) + 1
            link.refresh()
            if let value = link.value, value.serial == awaitingLink, !value.pending {
                awaitingLink = 0
                open(value)
            }
            return
        }
        text = query
        submitted = query
        BMKit.search(query)
    }

    private var hotList: some View {
        List {
            Group {
                Section("热搜榜") {
                    if let words = hot.value?.words, !words.isEmpty {
                        ForEach(Array(words.enumerated()), id: \.offset) { index, word in
                            Button {
                                submit(word.word)
                            } label: {
                                HStack(spacing: 14) {
                                    Text("\(index + 1)")
                                        .font(.headline.monospacedDigit())
                                        .foregroundStyle(index < 3 ? Color.brand : .secondary)
                                        .frame(width: 26)
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 6) {
                                            Text(word.word)
                                                .foregroundStyle(.primary)
                                            if word.marked {
                                                Icon(.flame, size: 13)
                                                    .foregroundStyle(.red)
                                            }
                                        }
                                        if !word.note.isEmpty {
                                            Text(word.note)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        }
                                    }
                                }
                            }
                            .accessibilityIdentifier("hot.\(index)")
                        }
                    } else {
                        LoadState(loading: true, problem: "")
                    }
                }
            }
            .listRowBackground(Color.clear)
        }
        .listStyle(.plain)
        .pageBackground()
    }

    private var suggestions: some View {
        List {
            Group {
                Button {
                    submit(text)
                } label: {
                    Label("搜索“\(text)”", lucide: .search)
                }
                if let state = suggest.value {
                    ForEach(state.suggestions, id: \.self) { word in
                        Button {
                            submit(word)
                        } label: {
                            Label(word, lucide: .search)
                                .foregroundStyle(.primary)
                        }
                    }
                    if !state.artists.isEmpty {
                        Section("歌手") {
                            ForEach(state.artists.prefix(3)) { artist in
                                Button {
                                    router.open(.artist(artist.id))
                                } label: {
                                    ArtistRow(artist: artist)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    if !state.songs.isEmpty {
                        Section("单曲") {
                            ForEach(Array(state.songs.enumerated()), id: \.offset) { index, song in
                                SongRow(song: song) {
                                    app.play(state.songs, at: index)
                                }
                            }
                        }
                    }
                }
            }
            .listRowBackground(Color.clear)
        }
        .listStyle(.plain)
        .pageBackground()
    }
}

private struct SearchResults: View {
    enum Kind: Int, CaseIterable {
        case songs, playlists, albums, artists, podcasts, mvs, users, lyrics, voices

        var title: String {
            switch self {
            case .songs: return "单曲"
            case .playlists: return "歌单"
            case .albums: return "专辑"
            case .artists: return "歌手"
            case .podcasts: return "播客"
            case .mvs: return "视频"
            case .users: return "用户"
            case .lyrics: return "歌词"
            case .voices: return "声音"
            }
        }

        var bridged: BMSearchKind {
            switch self {
            case .songs: return .songs
            case .playlists: return .playlists
            case .albums: return .albums
            case .artists: return .artists
            case .podcasts: return .podcasts
            case .mvs: return .mvs
            case .users: return .users
            case .lyrics: return .lyrics
            case .voices: return .voices
            }
        }
    }

    let query: String
    @State private var kind: Kind = .songs

    var body: some View {
        VStack(spacing: 0) {
            Chips(options: Kind.allCases.map { ($0, $0.title) }, selection: $kind, identifier: "search.kind")
                .padding(.vertical, 6)
                .accessibilityIdentifier("search.kinds")
            ResultList(kind: kind)
                .id(kind)
        }
    }

    private struct ResultList: View {
        @Environment(AppModel.self) private var app
        @Environment(Router.self) private var router
        let kind: Kind
        @State private var listing: Live<SearchListing>

        init(kind: Kind) {
            self.kind = kind
            let bridged = kind.bridged
            _listing = State(initialValue: Live { BMKit.searchListing(bridged) })
        }

        var body: some View {
            let state = listing.value
            List {
                Group {
                    if let state, count(state) > 0 {
                        rows(state)
                        MoreFooter(loading: state.loading, more: state.more, problem: state.problem) {
                            if state.problem.isEmpty {
                                BMKit.moreSearch(kind.bridged)
                            } else {
                                BMKit.retrySearch(kind.bridged)
                            }
                        }
                        .listRowBackground(Color.clear)
                    } else {
                        LoadState(loading: state.map { $0.loading || !$0.started } ?? true, problem: state?.problem ?? "",
                                  empty: "没有找到相关结果") {
                            BMKit.retrySearch(kind.bridged)
                        }
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                    }
                }
                .listRowBackground(Color.clear)
            }
            .listStyle(.plain)
            .pageBackground()
            .accessibilityIdentifier("search.results")
            .task {
                BMKit.loadSearch(kind.bridged)
                await listing.follow()
            }
        }

        private func count(_ state: SearchListing) -> Int {
            switch kind {
            case .songs, .lyrics: return state.songs.count
            case .playlists: return state.playlists.count
            case .albums: return state.albums.count
            case .artists: return state.artists.count
            case .podcasts: return state.podcasts?.count ?? 0
            case .mvs: return state.mvs?.count ?? 0
            case .users: return state.users.count
            case .voices: return state.voices?.count ?? 0
            }
        }

        @ViewBuilder private func rows(_ state: SearchListing) -> some View {
            switch kind {
            case .songs, .lyrics:
                ForEach(Array(state.songs.enumerated()), id: \.offset) { index, song in
                    SongRow(song: song) {
                        app.play(state.songs, at: index)
                    }
                    .listRowBackground(Color.clear)
                }
            case .playlists:
                ForEach(state.playlists) { playlist in
                    NavigationLink(value: Route.playlist(playlist.id)) {
                        PlaylistRow(name: playlist.name, cover: playlist.cover,
                                    caption: "\(playlist.tracks) 首 · by \(playlist.creator) · 播放 \(Format.count(playlist.plays))")
                    }
                    .listRowBackground(Color.clear)
                }
            case .albums:
                ForEach(state.albums) { album in
                    NavigationLink(value: Route.album(album.id)) {
                        AlbumRow(album: album)
                    }
                    .listRowBackground(Color.clear)
                }
            case .artists:
                ForEach(state.artists) { artist in
                    NavigationLink(value: Route.artist(artist.id)) {
                        ArtistRow(artist: artist)
                    }
                    .listRowBackground(Color.clear)
                }
            case .podcasts:
                ForEach(state.podcasts ?? []) { podcast in
                    NavigationLink(value: Route.podcast(podcast.id)) {
                        PlaylistRow(name: podcast.name, cover: podcast.cover,
                                    caption: [podcast.host, "\(podcast.programs) 期"].filter { !$0.isEmpty }
                                        .joined(separator: " · "))
                    }
                    .listRowBackground(Color.clear)
                }
            case .mvs:
                ForEach(state.mvs ?? []) { mv in
                    Button {
                        app.mv = mv.id
                    } label: {
                        MvRow(mv: mv)
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(Color.clear)
                }
            case .users:
                ForEach(state.users) { user in
                    NavigationLink(value: Route.user(user.id)) {
                        HStack(spacing: 12) {
                            AvatarImage(url: user.avatar, size: 44)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(user.nickname)
                                if !user.signature.isEmpty {
                                    Text(user.signature)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                            }
                        }
                    }
                    .listRowBackground(Color.clear)
                }
            case .voices:
                ForEach(state.voices ?? []) { voice in
                    Button {
                        BMKit.playProgram(voice.id)
                    } label: {
                        PlaylistRow(name: voice.name, cover: voice.cover,
                                    caption: [voice.host, Format.duration(milliseconds: voice.durationMs)]
                                        .filter { !$0.isEmpty }.joined(separator: " · "))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(Color.clear)
                }
            }
        }
    }
}
