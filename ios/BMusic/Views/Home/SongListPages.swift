import SwiftUI

struct SongListPage<Header: View>: View {
    @Environment(AppModel.self) private var app
    let title: String
    let songs: [Song]
    var loading: Bool
    var problem: String
    var empty: String = "暂无歌曲"
    var retry: (() -> Void)? = nil
    @ViewBuilder var header: () -> Header

    var body: some View {
        List {
            Group {
                Section {
                    header()
                        .listRowInsets(EdgeInsets())
                        .listRowSeparator(.hidden)
                    HStack {
                        PlayAllButton(songs: songs) {
                            app.play(songs)
                        }
                        Spacer()
                    }
                    .listRowSeparator(.hidden)
                }
                if songs.isEmpty {
                    LoadState(loading: loading, problem: problem, empty: empty, retry: retry)
                        .listRowSeparator(.hidden)
                } else {
                    ForEach(Array(songs.enumerated()), id: \.offset) { index, song in
                        SongRow(song: song) {
                            app.play(songs, at: index)
                        }
                    }
                }
            }
            .listRowBackground(Color.clear)
        }
        .listStyle(.plain)
        .pageBackground()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct GradientHeader: View {
    let title: String
    let subtitle: String
    let icon: Lucide
    var badge: String? = nil
    let palette: MeshPalette

    var body: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 6) {
                if let badge {
                    Text(badge)
                        .font(.system(size: 54, weight: .heavy, design: .rounded))
                } else {
                    Icon(icon, size: 44)
                }
                Text(title)
                    .font(.title2.weight(.bold))
                Text(subtitle)
                    .font(.subheadline)
                    .opacity(0.85)
            }
            Spacer()
        }
        .foregroundStyle(.white)
        .padding(20)
        .padding(.bottom, 24)
        .frame(maxWidth: .infinity, minHeight: 194, alignment: .bottomLeading)
        .background {
            MeshBackdrop(palette: palette)
                .mask {
                    LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.8),
                                           .init(color: .clear, location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                }
        }
    }
}

struct DailyView: View {
    @State private var daily = Live<DailyState>(BMKit.daily)

    var body: some View {
        let state = daily.value
        SongListPage(title: "每日推荐", songs: state?.songs ?? [], loading: state?.loading ?? true,
                     problem: state?.problem ?? "") {
            GradientHeader(title: "每日推荐", subtitle: "根据你的音乐口味生成，每天 6:00 更新",
                           icon: .calendarCheck, badge: "\(Calendar.current.component(.day, from: .now))",
                           palette: .daily)
        }
        .task {
            await daily.follow()
        }
    }
}

struct RadarView: View {
    @State private var radar = Live<RadarState>(BMKit.radar)

    var body: some View {
        let state = radar.value
        SongListPage(title: state?.name.isEmpty == false ? state!.name : "私人雷达", songs: state?.songs ?? [],
                     loading: state.map { $0.loading || !$0.loaded } ?? true, problem: "") {
            GradientHeader(title: state?.name.isEmpty == false ? state!.name : "私人雷达",
                           subtitle: state?.hint.isEmpty == false ? state!.hint : "发现你可能喜欢的歌",
                           icon: .radioTower, palette: .radar)
        }
        .task {
            await radar.follow()
        }
    }
}

struct RecentView: View {
    @Environment(AppModel.self) private var app
    @State private var recent = Live<RecentState>(BMKit.recent)

    var body: some View {
        let state = recent.value
        Group {
            if app.signedIn {
                SongListPage(title: "最近播放", songs: state?.items.map(\.song) ?? [],
                             loading: state.map { $0.loading || !$0.loaded && $0.problem.isEmpty } ?? true,
                             problem: state?.problem ?? "", empty: "还没有播放记录", retry: { BMKit.refreshRecent() }) {
                    EmptyView()
                }
                .refreshable {
                    BMKit.refreshRecent()
                    await recent.wait { !$0.loading }
                }
            } else {
                SignInPrompt(message: "登录后查看最近播放的歌曲")
                    .padding()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .pageBackground()
                    .navigationTitle("最近播放")
            }
        }
        .task {
            await recent.follow()
        }
    }
}
