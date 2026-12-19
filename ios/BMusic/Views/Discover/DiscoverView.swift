import SwiftUI

struct DiscoverView: View {
    enum Tab: String, CaseIterable {
        case charts = "排行榜"
        case plaza = "歌单广场"
        case albums = "新碟上架"
    }

    @State private var tab: Tab = .charts

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Picker("分类", selection: $tab) {
                    ForEach(Tab.allCases, id: \.self) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .accessibilityIdentifier("discover.tabs")
                switch tab {
                case .charts: ChartsSection()
                case .plaza: PlazaSection()
                case .albums: LatestAlbumsSection()
                }
            }
            .padding(.vertical)
        }
        .navigationTitle("精选")
        .pageBackground()
        .rootToolbar()
    }
}

private struct ChartsSection: View {
    @Environment(Router.self) private var router
    @State private var charts = Live<ChartsState>(BMKit.charts)

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            if let state = charts.value, !state.official.isEmpty || !state.others.isEmpty {
                SectionTitle(title: "官方榜")
                    .padding(.horizontal)
                LazyVStack(spacing: 12) {
                    ForEach(state.official) { chart in
                        Button {
                            router.open(.playlist(chart.id))
                        } label: {
                            OfficialChartRow(chart: chart)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
                SectionTitle(title: "更多榜单")
                    .padding(.horizontal)
                LazyVGrid(columns: Grid.cards, spacing: 16) {
                    ForEach(state.others) { chart in
                        Button {
                            router.open(.playlist(chart.id))
                        } label: {
                            PlaylistCard(name: chart.name, cover: chart.cover, plays: chart.plays, caption: chart.update)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
            } else {
                LoadState(loading: charts.value.map { $0.loading || !$0.loaded && $0.problem.isEmpty } ?? true,
                          problem: charts.value?.problem ?? "") {
                    BMKit.refreshCharts()
                }
            }
        }
        .task {
            await charts.follow()
        }
    }
}

private struct OfficialChartRow: View {
    @Environment(\.theme) private var theme
    let chart: Chart

    var body: some View {
        HStack(spacing: 14) {
            CoverImage(url: chart.cover, size: 240, corner: 10)
                .frame(width: 96, height: 96)
                .overlay(alignment: .bottomLeading) {
                    Text(chart.update)
                        .font(.caption2)
                        .foregroundStyle(.white)
                        .padding(6)
                        .shadow(radius: 2)
                }
            VStack(alignment: .leading, spacing: 6) {
                Text(chart.name)
                    .font(.headline)
                ForEach(Array(chart.preview.prefix(3).enumerated()), id: \.offset) { index, item in
                    HStack(spacing: 6) {
                        Text("\(index + 1)")
                            .font(.caption.weight(.bold).monospacedDigit())
                            .foregroundStyle(index == 0 ? Color.brand : .secondary)
                        Text("\(item.name) - \(item.artist)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(theme.surfaceRaised, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .contentShape(Rectangle())
    }
}

private struct PlazaSection: View {
    @Environment(Router.self) private var router
    @State private var category = "全部"

    static let categories = ["全部", "华语", "欧美", "日语", "韩语", "粤语", "流行", "摇滚", "民谣", "电子", "说唱",
                             "轻音乐", "古风", "ACG", "影视原声", "治愈", "学习", "运动", "夜晚"]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Self.categories, id: \.self) { name in
                        Button {
                            category = name
                        } label: {
                            Text(name)
                                .font(.subheadline)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(category == name ? Color.brand : Color.secondary.opacity(0.12),
                                            in: Capsule())
                                .foregroundStyle(category == name ? .white : .primary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
            }
            PlazaGrid(category: category)
                .id(category)
        }
    }
}

private struct PlazaGrid: View {
    @Environment(Router.self) private var router
    let category: String
    @State private var plaza: Live<PlazaState>

    init(category: String) {
        self.category = category
        _plaza = State(initialValue: Live { BMKit.plaza(category) })
    }

    var body: some View {
        let state = plaza.value
        VStack {
            if let state, !state.playlists.isEmpty {
                LazyVGrid(columns: Grid.cards, spacing: 16) {
                    ForEach(state.playlists) { playlist in
                        Button {
                            router.open(.playlist(playlist.id))
                        } label: {
                            PlaylistCard(name: playlist.name, cover: playlist.cover, plays: playlist.plays)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
                MoreFooter(loading: state.loading, more: state.more, problem: state.problem) {
                    BMKit.morePlaza(category)
                }
            } else {
                LoadState(loading: state?.loading ?? true, problem: state?.problem ?? "") {
                    BMKit.morePlaza(category)
                }
            }
        }
        .task {
            await plaza.follow()
        }
    }
}

private struct LatestAlbumsSection: View {
    @State private var area = "ALL"

    static let areas: [(code: String, name: String)] = [("ALL", "全部"), ("ZH", "华语"), ("EA", "欧美"), ("KR", "韩国"),
                                                        ("JP", "日本")]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Picker("地区", selection: $area) {
                ForEach(Self.areas, id: \.code) { item in
                    Text(item.name).tag(item.code)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            LatestAlbumsGrid(area: area)
                .id(area)
        }
    }
}

private struct LatestAlbumsGrid: View {
    @Environment(Router.self) private var router
    let area: String
    @State private var albums: Live<LatestAlbumsState>

    init(area: String) {
        self.area = area
        _albums = State(initialValue: Live { BMKit.latestAlbums(area) })
    }

    var body: some View {
        let state = albums.value
        VStack {
            if let state, !state.albums.isEmpty {
                LazyVGrid(columns: Grid.cards, spacing: 16) {
                    ForEach(state.albums) { album in
                        Button {
                            router.open(.album(album.id))
                        } label: {
                            PlaylistCard(name: album.name, cover: album.cover, caption: album.artists)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
                MoreFooter(loading: state.loading, more: state.more, problem: state.problem) {
                    BMKit.moreLatestAlbums(area)
                }
            } else {
                LoadState(loading: state?.loading ?? true, problem: state?.problem ?? "") {
                    BMKit.moreLatestAlbums(area)
                }
            }
        }
        .task {
            await albums.follow()
        }
    }
}
