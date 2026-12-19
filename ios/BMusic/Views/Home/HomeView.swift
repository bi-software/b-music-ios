import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var app
    @Environment(Router.self) private var router
    @State private var home = Live<HomeState>(BMKit.home)

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 26) {
                if app.signedIn {
                    shortcuts
                } else if !(app.account.value?.restoring ?? false) {
                    SignInPrompt()
                        .padding(.horizontal)
                }
                if let home = home.value {
                    if home.sections.isEmpty {
                        LoadState(loading: home.loading || !home.loaded && home.problem.isEmpty,
                                  problem: home.problem) {
                            BMKit.refreshHome()
                        }
                    }
                    ForEach(home.sections) { section in
                        HomeSectionView(section: section)
                    }
                } else {
                    LoadState(loading: true, problem: "")
                }
            }
            .padding(.vertical)
        }
        .navigationTitle(greeting)
        .pageBackground()
        .rootToolbar()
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
            BMKit.refreshHome()
            await home.wait { !$0.loading }
        }
        .task {
            await home.follow()
        }
        .onChange(of: app.signedIn) { _, _ in
            BMKit.refreshHome()
        }
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: .now)
        switch hour {
        case 5..<11: return "早上好"
        case 11..<14: return "中午好"
        case 14..<18: return "下午好"
        default: return "晚上好"
        }
    }

    private var shortcuts: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ShortcutCard(title: "每日推荐", subtitle: "根据你的口味生成", icon: .calendarCheck,
                             badge: "\(Calendar.current.component(.day, from: .now))", palette: .daily) {
                    router.open(.daily)
                }
                .accessibilityIdentifier("home.daily")
                ShortcutCard(title: "私人雷达", subtitle: "发现你可能喜欢的歌", icon: .radioTower, palette: .radar) {
                    router.open(.radar)
                }
                ShortcutCard(title: "私人漫游", subtitle: "一直播放，不停歇", icon: .orbit, palette: .roam) {
                    BMKit.roam()
                    app.showingPlayer = true
                }
                ShortcutCard(title: "最近播放", subtitle: "听过的歌都在这里", icon: .history, palette: .recent) {
                    router.open(.recent)
                }
            }
            .padding(.horizontal)
        }
    }
}

private struct ShortcutCard: View {
    let title: String
    let subtitle: String
    let icon: Lucide
    var badge: String? = nil
    let palette: MeshPalette
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Icon(icon, size: 26)
                    Spacer()
                    if let badge {
                        Text(badge)
                            .font(.system(size: 30, weight: .heavy, design: .rounded))
                    }
                }
                Spacer(minLength: 12)
                Text(title)
                    .font(.headline)
                Text(subtitle)
                    .font(.caption)
                    .opacity(0.85)
                    .lineLimit(1)
            }
            .foregroundStyle(.white)
            .padding(14)
            .frame(width: 150, height: 130, alignment: .leading)
            .background {
                MeshBackdrop(palette: palette)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(.white.opacity(0.14), lineWidth: 0.5)
            }
        }
        .buttonStyle(.plain)
    }
}

private struct HomeSectionView: View {
    @Environment(AppModel.self) private var app
    @Environment(Router.self) private var router
    let section: HomeSection

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: section.title)
                .padding(.horizontal)
            if !section.playlists.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 14) {
                        ForEach(section.playlists) { playlist in
                            Button {
                                router.open(.playlist(playlist.id))
                            } label: {
                                PlaylistCard(name: playlist.name, cover: playlist.cover, plays: playlist.plays)
                                    .frame(width: 140)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal)
                }
            }
            if !section.songs.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHGrid(rows: Array(repeating: GridItem(.fixed(56), spacing: 6), count: min(3, section.songs.count)),
                              spacing: 18) {
                        ForEach(Array(section.songs.enumerated()), id: \.offset) { index, song in
                            SongRow(song: song) {
                                app.play(section.songs, at: index)
                            }
                            .frame(width: 300)
                        }
                    }
                    .padding(.horizontal)
                }
                .scrollTargetBehavior(.viewAligned)
            }
        }
    }
}
