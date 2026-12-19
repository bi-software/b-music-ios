import SwiftUI

struct PodcastHomeView: View {
    @Environment(AppModel.self) private var app
    @Environment(Router.self) private var router
    @Environment(\.theme) private var theme
    @State private var discover = Live<PodcastDiscoverState>(BMKit.podcastDiscover)
    @State private var voices = Live<VoicesState>(BMKit.voices)

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 26) {
                if let state = discover.value {
                    if !state.categories.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(state.categories) { category in
                                    Button {
                                        router.open(.podcastCategory(category.id, category.name))
                                    } label: {
                                        Text(category.name)
                                            .font(.system(size: 14))
                                            .foregroundStyle(theme.textSecondary)
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 7)
                                            .background(theme.surfaceRaised, in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                    }
                    if app.signedIn, let items = voices.value?.items, !items.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            SectionTitle(title: "推荐声音")
                                .padding(.horizontal, 16)
                            ScrollView(.horizontal, showsIndicators: false) {
                                LazyHStack(alignment: .top, spacing: 14) {
                                    ForEach(Array(items.prefix(20).enumerated()), id: \.element.id) { index, program in
                                        Button {
                                            BMKit.playVoice(index)
                                        } label: {
                                            VoiceCard(program: program)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.horizontal, 16)
                            }
                        }
                    }
                    ForEach(state.sections) { section in
                        VStack(alignment: .leading, spacing: 12) {
                            SectionTitle(title: section.title)
                                .padding(.horizontal, 16)
                            LazyVGrid(columns: Grid.cards, spacing: 18) {
                                ForEach(section.radios) { radio in
                                    NavigationLink(value: Route.podcast(radio.id)) {
                                        PlaylistCard(name: radio.name, cover: radio.cover, plays: radio.plays,
                                                     caption: radio.host)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                    }
                    if state.sections.isEmpty {
                        LoadState(loading: state.loading || !state.loaded, problem: state.problem,
                                  retry: { BMKit.refreshPodcasts() })
                    }
                } else {
                    LoadState(loading: true, problem: "")
                }
            }
            .padding(.vertical, 12)
        }
        .themedPage(theme)
        .navigationTitle("播客")
        .rootToolbar()
        .refreshable {
            BMKit.refreshPodcasts()
            await discover.wait { !$0.loading }
        }
        .task {
            await withTaskGroup(of: Void.self) { group in
                group.addTask { await discover.follow() }
                group.addTask { await voices.follow(every: .seconds(1)) }
            }
        }
        .accessibilityIdentifier("page.podcast")
    }
}

private struct VoiceCard: View {
    @Environment(\.theme) private var theme
    let program: Program

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            CoverImage(url: program.cover, size: 300, corner: 10)
                .frame(width: 140, height: 140)
                .overlay(alignment: .bottomTrailing) {
                    Icon(.play, size: 16)
                        .foregroundStyle(.white)
                        .padding(7)
                        .background(.black.opacity(0.35), in: Circle())
                        .padding(6)
                }
            Text(program.name)
                .font(.footnote)
                .foregroundStyle(theme.textPrimary)
                .lineLimit(2, reservesSpace: true)
            Text(program.radio)
                .font(.caption)
                .foregroundStyle(theme.textMuted)
                .lineLimit(1)
        }
        .frame(width: 140)
    }
}

struct RadioRow: View {
    @Environment(\.theme) private var theme
    let radio: Radio

    var body: some View {
        HStack(spacing: 12) {
            CoverImage(url: radio.cover, size: 160, corner: 8)
                .frame(width: 60, height: 60)
            VStack(alignment: .leading, spacing: 4) {
                Text(radio.name)
                    .foregroundStyle(theme.textPrimary)
                    .lineLimit(1)
                Text(radio.host.isEmpty ? radio.category : radio.host)
                    .font(.caption)
                    .foregroundStyle(theme.textMuted)
                    .lineLimit(1)
                if radio.programs > 0 || radio.subscribers > 0 {
                    Text("\(radio.programs) 期 · \(Format.count(radio.subscribers)) 订阅")
                        .font(.caption2)
                        .foregroundStyle(theme.textFaint)
                }
            }
        }
    }
}

struct PodcastCategoryView: View {
    @Environment(\.theme) private var theme
    let id: Int64
    let name: String
    @State private var listing: Live<RadioListing>

    init(id: Int64, name: String) {
        self.id = id
        self.name = name
        _listing = State(initialValue: Live { BMKit.podcastCategory(id) })
    }

    var body: some View {
        List {
            if let state = listing.value {
                ForEach(state.radios) { radio in
                    NavigationLink(value: Route.podcast(radio.id)) {
                        RadioRow(radio: radio)
                    }
                    .themedRow(theme)
                }
                if state.radios.isEmpty {
                    LoadState(loading: state.loading || state.more, problem: state.problem)
                        .listRowBackground(Color.clear)
                } else {
                    MoreFooter(loading: state.loading, more: state.more, problem: state.problem) {
                        BMKit.morePodcastCategory(id)
                    }
                    .listRowBackground(Color.clear)
                }
            }
        }
        .themedList(theme)
        .navigationTitle(name)
        .task {
            await listing.follow()
        }
    }
}

struct PodcastView: View {
    @Environment(AppModel.self) private var app
    @Environment(Router.self) private var router
    @Environment(\.theme) private var theme
    let id: Int64
    @State private var detail: Live<PodcastDetail>

    init(id: Int64) {
        self.id = id
        _detail = State(initialValue: Live { BMKit.podcast(id) })
    }

    var body: some View {
        List {
            if let state = detail.value, state.loaded {
                header(state.radio)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                Section {
                    ForEach(Array(state.programs.enumerated()), id: \.element.id) { index, program in
                        ProgramRow(program: program, index: index) {
                            BMKit.playPodcast(id, index: index)
                        }
                        .themedRow(theme)
                    }
                    MoreFooter(loading: state.listing, more: state.more, problem: state.listProblem) {
                        BMKit.morePrograms(id)
                    }
                    .listRowBackground(Color.clear)
                } header: {
                    Text("共 \(state.total) 期")
                }
            } else {
                LoadState(loading: detail.value?.problem.isEmpty ?? true, problem: detail.value?.problem ?? "",
                          retry: { BMKit.openPodcast(id) })
                    .listRowBackground(Color.clear)
            }
        }
        .themedList(theme)
        .navigationTitle(detail.value?.radio.name ?? "播客")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            BMKit.openPodcast(id)
            await detail.follow()
        }
    }

    private func header(_ radio: Radio) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 16) {
                CoverImage(url: radio.cover, size: 400, corner: 12)
                    .frame(width: 120, height: 120)
                VStack(alignment: .leading, spacing: 6) {
                    Text(radio.name)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(theme.textPrimary)
                    if !radio.host.isEmpty {
                        Button {
                            if radio.hostId > 0 {
                                router.open(.user(radio.hostId))
                            }
                        } label: {
                            Text(radio.host)
                                .font(.subheadline)
                                .foregroundStyle(theme.textMuted)
                        }
                        .buttonStyle(.plain)
                    }
                    Text([radio.category, "\(Format.count(radio.subscribers)) 订阅"].filter { !$0.isEmpty }
                            .joined(separator: " · "))
                        .font(.caption)
                        .foregroundStyle(theme.textFaint)
                    Button {
                        guard app.requireSignIn() else {
                            return
                        }
                        BMKit.subscribePodcast(radio.id, on: !radio.subscribed)
                    } label: {
                        LucideTitle(radio.subscribed ? "已订阅" : "订阅", lucide: radio.subscribed ? .check : .plus)
                            .font(.subheadline.weight(.semibold))
                    }
                    .buttonStyle(.pill)
                    .tint(radio.subscribed ? theme.textMuted : theme.accent)
                    .accessibilityIdentifier("podcast.subscribe")
                }
            }
            if !radio.description.isEmpty {
                Text(radio.description)
                    .font(.footnote)
                    .foregroundStyle(theme.textMuted)
                    .lineLimit(4)
            }
        }
        .padding(.vertical, 8)
    }
}

struct ProgramRow: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    let program: Program
    let index: Int
    let play: () -> Void

    var body: some View {
        let current = app.player.value?.song?.id == program.song.id && program.song.id != 0
        Button(action: play) {
            HStack(spacing: 12) {
                Text("\(program.serial > 0 ? program.serial : index + 1)")
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(current ? theme.accent : theme.textFaint)
                    .frame(width: 34)
                VStack(alignment: .leading, spacing: 4) {
                    Text(program.name)
                        .foregroundStyle(current ? theme.accent : theme.textPrimary)
                        .lineLimit(2)
                    Text([Format.date(milliseconds: program.created), Format.duration(milliseconds: program.durationMs),
                          program.listeners > 0 ? "\(Format.count(program.listeners)) 次播放" : ""]
                            .filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.caption)
                        .foregroundStyle(theme.textMuted)
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("program.\(program.id)")
    }
}

struct MyPodcastsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    @State private var listing = Live<RadioListing>(BMKit.subscribedPodcasts)

    var body: some View {
        List {
            if !app.signedIn {
                SignInPrompt()
                    .listRowBackground(Color.clear)
            } else if let state = listing.value {
                ForEach(state.radios) { radio in
                    NavigationLink(value: Route.podcast(radio.id)) {
                        RadioRow(radio: radio)
                    }
                    .themedRow(theme)
                }
                if state.radios.isEmpty {
                    LoadState(loading: state.loading || state.more, problem: state.problem, empty: "还没有订阅播客")
                        .listRowBackground(Color.clear)
                } else {
                    MoreFooter(loading: state.loading, more: state.more, problem: state.problem) {
                        BMKit.moreSubscribedPodcasts()
                    }
                    .listRowBackground(Color.clear)
                }
            }
        }
        .themedList(theme)
        .navigationTitle("我的播客")
        .refreshable {
            BMKit.refreshSubscribedPodcasts()
            await listing.wait { !$0.loading }
        }
        .task {
            await listing.follow()
        }
    }
}
