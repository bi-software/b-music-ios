import SwiftUI

struct NowPlayingView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var showingLyrics = ProcessInfo.processInfo.arguments.contains("-BMusicShowLyrics")
    @State private var lyrics = Live<LyricsState>(BMKit.lyrics)
    @State private var lyricsEdge: CGFloat = 0

    private func white(_ lit: Double) -> Color {
        Color.white.opacity(lit)
    }

    var body: some View {
        @Bindable var app = app
        let state = app.player.value
        let song = state?.song
        ZStack {
            BlobBackdrop(cover: song?.cover ?? "", animate: state?.playing ?? false)
            if let state, let song {
                GeometryReader { proxy in
                    let wide = proxy.size.width > proxy.size.height * 0.9 && proxy.size.width > 700
                    let staging = proxy.size.width >= 700 && (wide || showingLyrics) && staged
                    VStack(spacing: 0) {
                        topBar(song, lyricsShown: wide || showingLyrics,
                               switchAt: wide && !staging ? lyricsEdge + ScrollLyricsView.textInset : nil)
                        if staging {
                            stage(state, song, wide: wide)
                                .transition(.opacity)
                        } else if wide {
                            HStack(spacing: 48) {
                                VStack(spacing: 26) {
                                    Artwork(cover: song.cover, playing: state.playing)
                                        .frame(maxWidth: min(440, proxy.size.height * 0.48))
                                        .accessibilityIdentifier("player.artwork")
                                    details(state, song)
                                    SeekBand(height: 5, fill: white(0.92), track: white(0.18), clockColor: white(0.6))
                                    TransportControls(state: state, icon: 28, play: 36, spacing: 22, rest: white(0.92))
                                    tools(state, song, captions: false)
                                }
                                .frame(maxWidth: 460)
                                LyricsPanel(state: lyrics.value)
                                    .frame(maxWidth: .infinity)
                                    .onGeometryChange(for: CGFloat.self) { proxy in
                                        proxy.frame(in: .named("player")).minX
                                    } action: { edge in
                                        lyricsEdge = edge
                                    }
                            }
                            .padding(.horizontal, 48)
                            .padding(.bottom, 28)
                            .transition(.opacity)
                        } else {
                            Group {
                                if showingLyrics {
                                    LyricsPanel(state: lyrics.value, blankTap: {
                                        withAnimation(.easeInOut(duration: 0.25)) {
                                            showingLyrics = false
                                        }
                                    }, swipeBack: {
                                        showingLyrics = false
                                    })
                                    .padding(.horizontal, 10)
                                } else {
                                    Artwork(cover: song.cover, playing: state.playing)
                                        .padding(.horizontal, 30)
                                        .frame(maxHeight: .infinity)
                                        .contentShape(Rectangle())
                                        .onTapGesture {
                                            withAnimation(.easeInOut(duration: 0.25)) {
                                                showingLyrics = true
                                            }
                                        }
                                        .accessibilityIdentifier("player.artwork")
                                }
                            }
                            .accessibilityAction(named: showingLyrics ? "显示封面" : "显示歌词") {
                                showingLyrics.toggle()
                            }
                            VStack(spacing: 18) {
                                details(state, song)
                                SeekBand(height: 5, fill: white(0.92), track: white(0.18), clockColor: white(0.6))
                                TransportControls(state: state, icon: 28, play: 38, spacing: 14, rest: white(0.92))
                                tools(state, song)
                            }
                            .padding(.horizontal, 26)
                            .padding(.bottom, 14)
                        }
                    }
                    .coordinateSpace(.named("player"))
                    .animation(.easeInOut(duration: 0.35), value: staging)
                }
            } else {
                VStack(spacing: 16) {
                    Icon(.music, size: 48)
                    Text("没有正在播放的歌曲")
                    Button("关闭") {
                        dismiss()
                    }
                }
                .foregroundStyle(.white)
            }
        }
        .environment(\.colorScheme, .dark)
        .modifier(LyricsFeedModifier(lyrics: lyrics))
        .modifier(AppSheets(active: app.mv == nil))
        .modifier(MvCover(active: true))
    }

    private var staged: Bool {
        guard app.lyricMotion else {
            return false
        }
        guard let value = lyrics.value else {
            return true
        }
        switch value.state {
        case "ready": return value.synced && !value.lines.isEmpty
        case "loading": return true
        case "idle": return (app.player.value?.song?.id ?? 0) > 0
        default: return false
        }
    }

    private func stage(_ state: PlayerState, _ song: Song, wide: Bool) -> some View {
        VStack(spacing: 0) {
            LyricsPanel(state: lyrics.value, blankTap: wide ? nil : {
                withAnimation(.easeInOut(duration: 0.25)) {
                    showingLyrics = false
                }
            }, swipeBack: wide ? nil : {
                showingLyrics = false
            })
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("player.stage")
            SeekBand(height: 5, fill: white(0.92), track: white(0.18), clockColor: white(0.6))
                .padding(.top, 8)
            BarZones(gap: 16) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 2) {
                        Text(song.name)
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(white(0.96))
                            .lineLimit(1)
                            .accessibilityIdentifier("player.title")
                        if song.id > 0 {
                            GlyphButton(glyph: .heart, size: 20, filled: state.liked,
                                        tint: state.liked ? Color(red: 1, green: 0.36, blue: 0.4) : white(0.85),
                                        label: state.liked ? "取消喜欢" : "喜欢", identifier: "player.like") {
                                app.toggleLike(song)
                            }
                            .padding(.vertical, -6)
                        }
                    }
                    artistButton(song, size: 14)
                }
                TransportControls(state: state, icon: 26, play: 32, spacing: 10, rest: white(0.92))
                tools(state, song, captions: !wide, compact: true)
            }
        }
        .padding(.horizontal, 48)
        .padding(.bottom, 18)
    }

    private func artistButton(_ song: Song, size: CGFloat) -> some View {
        Button {
            if let artist = song.artistIds.first(where: { $0 > 0 }) {
                dismiss()
                app.router.open(.artist(artist))
            }
        } label: {
            Text(song.artists)
                .font(.system(size: size))
                .foregroundStyle(white(0.62))
                .lineLimit(1)
        }
        .buttonStyle(.plain)
    }

    private func topBar(_ song: Song, lyricsShown: Bool, switchAt: CGFloat?) -> some View {
        let ready = lyrics.value.map { $0.state == "ready" && !$0.lines.isEmpty } ?? false
        return HStack(spacing: 0) {
            Button {
                dismiss()
            } label: {
                GlyphView(.chevronDown, size: 26)
                    .frame(width: 48, height: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel("收起")
            .accessibilityIdentifier("player.close")
            Spacer()
            if lyricsShown && ready && lyrics.value?.translated == true {
                Button {
                    app.lyricTranslation.toggle()
                } label: {
                    GlyphView(.languages, size: 22)
                        .foregroundStyle(white(app.lyricTranslation ? 0.92 : 0.4))
                        .frame(width: 44, height: 48)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(app.lyricTranslation ? "隐藏翻译" : "显示翻译")
                .accessibilityIdentifier("lyrics.translation")
            }
            Menu {
                SongMenuItems(song: song)
                    .environment(app.router)
            } label: {
                GlyphView(.ellipsis, size: 26)
                    .frame(width: 48, height: 48)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("更多")
        }
        .overlay(alignment: switchAt == nil ? .center : .leading) {
            if lyricsShown && ready && lyrics.value?.synced == true {
                LyricModeSwitch()
                    .offset(x: switchAt.map { $0 - 12 } ?? 0)
            } else {
                Capsule()
                    .fill(white(0.3))
                    .frame(width: 40, height: 5)
            }
        }
        .foregroundStyle(white(0.85))
        .padding(.horizontal, 12)
    }

    private func details(_ state: PlayerState, _ song: Song) -> some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(song.name)
                    .font(.system(size: 21, weight: .bold))
                    .foregroundStyle(white(1))
                    .lineLimit(1)
                    .accessibilityIdentifier("player.title")
                artistButton(song, size: 16)
            }
            Spacer()
            if song.id > 0 {
                GlyphButton(glyph: .heart, size: 28, filled: state.liked,
                            tint: state.liked ? Color(red: 1, green: 0.36, blue: 0.4) : white(0.92),
                            label: state.liked ? "取消喜欢" : "喜欢", identifier: "player.like") {
                    app.toggleLike(song)
                }
            }
        }
    }

    private func tools(_ state: PlayerState, _ song: Song, captions: Bool = true, compact: Bool = false) -> some View {
        HStack(spacing: 0) {
            QualityMenu(state: state) {
                GlyphView(.quality, size: 22)
                    .frame(width: 44, height: 44)
            }
            gap(compact)
            SpeedMenu(state: state) {
                GlyphView(.gauge, size: 22)
                    .frame(width: 44, height: 44)
            }
            gap(compact)
            if song.id > 0 {
                GlyphButton(glyph: .comment, size: 22, tint: white(0.7), label: "评论") {
                    dismiss()
                    app.router.open(.comments(CommentTarget(kind: .song, id: song.id, title: song.name)))
                }
                gap(compact)
                GlyphButton(glyph: .download, size: 22, tint: BMKit.downloaded(song.id) ? .white : white(0.7),
                            label: "下载") {
                    app.download([song])
                }
                gap(compact)
            }
            if state.playMode == .heart || state.playMode == .roam {
                GlyphButton(glyph: .thumbsDown, size: 22, tint: white(0.7), label: "不喜欢这首") {
                    BMKit.dislike()
                }
                gap(compact)
            }
            GlyphButton(glyph: .headphones, size: 22, tint: app.togetherActive ? .white : white(0.7),
                        label: app.togetherActive ? "一起听中" : "一起听", identifier: "player.together") {
                if app.requireSignIn() {
                    app.showingTogether = true
                }
            }
            if compact {
                VolumeButton(volume: state.volume, tint: white(0.7), lit: white(1), track: white(0.2), size: 22)
            }
            if captions {
                gap(compact)
                GlyphButton(glyph: .captions, size: 22, tint: showingLyrics ? .white : white(0.7),
                            label: showingLyrics ? "显示封面" : "显示歌词") {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        showingLyrics.toggle()
                    }
                }
            }
        }
        .foregroundStyle(white(0.7))
        .fixedSize(horizontal: compact, vertical: false)
    }

    @ViewBuilder private func gap(_ compact: Bool) -> some View {
        if !compact {
            Spacer()
        }
    }
}

private struct Artwork: View {
    let cover: String
    let playing: Bool

    var body: some View {
        CoverImage(url: cover, size: 800, corner: 12)
            .aspectRatio(1, contentMode: .fit)
            .shadow(color: .black.opacity(0.4), radius: 26, y: 14)
            .scaleEffect(playing ? 1 : 0.84)
            .animation(.interpolatingSpring(stiffness: 260, damping: 19), value: playing)
    }
}
