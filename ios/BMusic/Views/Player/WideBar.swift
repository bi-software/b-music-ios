import SwiftUI

struct BarZones: Layout {
    var gap: CGFloat = 16

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let height = subviews.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0
        let width = proposal.width ?? subviews.reduce(0) { $0 + $1.sizeThatFits(.unspecified).width + gap }
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 3 else {
            return
        }
        let center = subviews[1].sizeThatFits(.unspecified)
        let side = ProposedViewSize(width: max(0, (bounds.width - center.width) / 2 - gap), height: bounds.height)
        subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading, proposal: side)
        subviews[1].place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: .unspecified)
        subviews[2].place(at: CGPoint(x: bounds.maxX, y: bounds.midY), anchor: .trailing, proposal: side)
    }
}

struct WideBarRow: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    let state: PlayerState
    let song: Song

    var body: some View {
        BarZones {
            Button {
                app.showingPlayer = true
            } label: {
                HStack(spacing: 12) {
                    CoverImage(url: song.cover, size: 120, corner: 8)
                        .frame(width: 44, height: 44)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(song.name)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(theme.textPrimary)
                        Text(song.artists)
                            .font(.system(size: 13))
                            .foregroundStyle(theme.textMuted)
                    }
                    .lineLimit(1)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(song.name)，\(song.artists)")
            .accessibilityHint("打开播放页")
            .accessibilityIdentifier("bar.open")
            TransportControls(state: state, icon: 21, play: 24, spacing: 2, rest: theme.textSecondary, scope: "mini")
            ViewThatFits(in: .horizontal) {
                tools(folded: [])
                tools(folded: [.comment, .together, .speed, .quality, .dislike])
                tools(folded: [.like, .comment, .together, .speed, .quality, .dislike, .volume])
            }
        }
    }

    private enum Tool {
        case dislike, like, comment, together, speed, quality, volume
    }

    private func usable(_ tool: Tool) -> Bool {
        switch tool {
        case .dislike: state.playMode == .heart || state.playMode == .roam
        case .like, .comment: song.id > 0
        default: true
        }
    }

    private func tools(folded: [Tool]) -> some View {
        let order: [Tool] = [.dislike, .like, .comment, .together, .speed, .quality, .volume]
        let shown = order.filter { usable($0) && !folded.contains($0) }
        let hidden = order.filter { usable($0) && folded.contains($0) }
        return HStack(spacing: 0) {
            if !hidden.isEmpty {
                Menu {
                    ForEach(hidden, id: \.self) { tool in
                        menuItem(tool)
                    }
                } label: {
                    GlyphView(.ellipsis, size: 20)
                        .foregroundStyle(theme.textMuted)
                        .frame(width: 40, height: 40)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("更多功能")
                .accessibilityIdentifier("bar.more")
            }
            ForEach(shown, id: \.self) { tool in
                button(tool)
            }
        }
        .fixedSize()
    }

    @ViewBuilder private func button(_ tool: Tool) -> some View {
        let rest = theme.textMuted
        switch tool {
        case .dislike:
            GlyphButton(glyph: .thumbsDown, size: 20, tint: rest, label: "不喜欢这首") {
                BMKit.dislike()
            }
        case .like:
            GlyphButton(glyph: .heart, size: 20, filled: state.liked, tint: state.liked ? theme.danger : rest,
                        label: state.liked ? "取消喜欢" : "喜欢", identifier: "bar.like") {
                app.toggleLike(song)
            }
        case .comment:
            GlyphButton(glyph: .comment, size: 20, tint: rest, label: "评论") {
                app.router.open(.comments(CommentTarget(kind: .song, id: song.id, title: song.name)))
            }
        case .together:
            GlyphButton(glyph: .headphones, size: 20, tint: app.togetherActive ? theme.textPrimary : rest,
                        label: app.togetherActive ? "一起听中" : "一起听", identifier: "bar.together") {
                if app.requireSignIn() {
                    app.showingTogether = true
                }
            }
        case .speed:
            SpeedMenu(state: state) {
                GlyphView(.gauge, size: 20)
                    .foregroundStyle(state.speed == 1 ? rest : theme.accent)
                    .frame(width: 40, height: 40)
            }
        case .quality:
            QualityMenu(state: state) {
                GlyphView(.quality, size: 20)
                    .foregroundStyle(rest)
                    .frame(width: 40, height: 40)
            }
        case .volume:
            VolumeButton(volume: state.volume, tint: rest, lit: theme.textPrimary, track: theme.overlay(40))
        }
    }

    @ViewBuilder private func menuItem(_ tool: Tool) -> some View {
        switch tool {
        case .dislike:
            Button("不喜欢这首") {
                BMKit.dislike()
            }
        case .like:
            Button(state.liked ? "取消喜欢" : "喜欢") {
                app.toggleLike(song)
            }
        case .comment:
            Button("评论") {
                app.router.open(.comments(CommentTarget(kind: .song, id: song.id, title: song.name)))
            }
        case .together:
            Button(app.togetherActive ? "一起听中" : "一起听") {
                if app.requireSignIn() {
                    app.showingTogether = true
                }
            }
        case .speed:
            SpeedMenu(state: state) {
                Text("倍速播放")
            }
        case .quality:
            QualityMenu(state: state) {
                Text("音质")
            }
        case .volume:
            Menu("音量") {
                ForEach([0, 25, 50, 75, 100], id: \.self) { percent in
                    Button(percent == 0 ? "静音" : "\(percent)%") {
                        BMKit.setVolume(Float(percent) / 100)
                    }
                }
            }
        }
    }
}

struct DockBar: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    @State private var tones = CoverToneCache.shared

    static let height: CGFloat = 64

    var body: some View {
        let state = app.player.value
        let song = state?.song
        let cover = song.flatMap { app.barTint ? tones.tones(for: $0.cover)?.average : nil }
        let fill = cover.map { theme.sidebarValue.mixed(with: $0, 0.3) } ?? theme.sidebarValue
        Group {
            if let state, let song {
                WideBarRow(state: state, song: song)
                    .task(id: song.cover) {
                        await tones.load(song.cover)
                    }
            } else {
                idle
            }
        }
        .padding(.horizontal, 20)
        .frame(height: Self.height)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .top) {
            ProgressLine(enabled: song != nil)
        }
        .gesture(DragGesture(minimumDistance: 24).onEnded { value in
            if song != nil && value.translation.height < -30 {
                app.showingPlayer = true
            }
        })
        .background {
            fill.color
                .animation(.easeOut(duration: 0.6), value: fill)
                .ignoresSafeArea(edges: .bottom)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("miniPlayer")
    }

    private var idle: some View {
        BarZones {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(theme.overlay(18))
                .frame(width: 44, height: 44)
                .overlay {
                    Icon(.music, size: 18)
                        .foregroundStyle(theme.textFaint)
                }
            HStack(spacing: 2) {
                ForEach([Glyph.repeatAll, .previous], id: \.self) { glyph in
                    GlyphView(glyph, size: 21).frame(width: 41, height: 41)
                }
                PlayPauseShape(t: 1)
                    .stroke(theme.textFaint, style: StrokeStyle(lineWidth: 2 * 21 / 24, lineCap: .round,
                                                                 lineJoin: .round))
                    .frame(width: 24 * 1.15, height: 24 * 1.15)
                    .frame(width: 48, height: 48)
                ForEach([Glyph.next, .listMusic], id: \.self) { glyph in
                    GlyphView(glyph, size: 21).frame(width: 41, height: 41)
                }
            }
            .foregroundStyle(theme.textFaint)
            .accessibilityHidden(true)
            if let volume = app.player.value?.volume {
                VolumeButton(volume: volume, tint: theme.textMuted, lit: theme.textPrimary, track: theme.overlay(40))
            } else {
                Color.clear.frame(width: 1, height: 1)
            }
        }
    }
}

private struct ProgressLine: View {
    @Environment(\.theme) private var theme
    let enabled: Bool
    @State private var dragging: Double?

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.25, paused: !enabled || dragging != nil)) { _ in
            let duration = BMKit.duration()
            let fraction = dragging ?? (duration > 0 ? min(1, max(0, BMKit.position() / duration)) : 0)
            GeometryReader { proxy in
                let thick: CGFloat = dragging == nil ? 2 : 4
                ZStack(alignment: .topLeading) {
                    theme.overlay(22)
                    theme.textPrimary.frame(width: proxy.size.width * (enabled ? fraction : 0))
                }
                .frame(height: thick)
                .padding(.top, 6)
                .frame(maxHeight: .infinity, alignment: .top)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard enabled, duration > 0 else {
                            return
                        }
                        dragging = min(1, max(0, value.location.x / max(proxy.size.width, 1)))
                    }
                    .onEnded { _ in
                        if let target = dragging, duration > 0 {
                            BMKit.seek(target * duration)
                        }
                        dragging = nil
                    })
                .animation(.easeOut(duration: 0.15), value: dragging == nil)
            }
            .frame(height: 12)
            .offset(y: -6)
        }
        .accessibilityElement()
        .accessibilityLabel("播放进度")
        .accessibilityIdentifier("bar.progress")
    }
}

struct VolumeButton: View {
    let volume: Float
    var tint: Color
    var lit: Color
    var track: Color
    var size: CGFloat = 20
    @State private var open = false

    var body: some View {
        Button {
            open = true
        } label: {
            GlyphView(volume <= 0 ? .volumeMute : volume < 0.5 ? .volumeLow : .volumeHigh, size: size)
                .foregroundStyle(open ? lit : tint)
                .frame(width: size + 20, height: size + 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("音量")
        .accessibilityValue("\(Int((volume * 100).rounded()))%")
        .accessibilityIdentifier("bar.volume")
        .popover(isPresented: $open, arrowEdge: .bottom) {
            VolumeColumn(volume: volume, tint: tint, lit: lit, track: track)
                .presentationCompactAdaptation(.popover)
        }
    }
}

private struct VolumeColumn: View {
    let volume: Float
    let tint: Color
    let lit: Color
    let track: Color
    @State private var shown: Float?
    @State private var before: Float = 0.6

    var body: some View {
        let value = shown ?? volume
        VStack(spacing: 10) {
            Text("\(Int((value * 100).rounded()))")
                .font(.system(size: 12, weight: .medium).monospacedDigit())
                .foregroundStyle(tint)
            GeometryReader { proxy in
                let height = proxy.size.height
                ZStack(alignment: .bottom) {
                    Capsule().fill(track).frame(width: 4)
                    Capsule().fill(lit).frame(width: 4, height: max(4, height * CGFloat(value)))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        let level = Float(min(1, max(0, 1 - drag.location.y / max(height, 1))))
                        shown = level
                        BMKit.setVolume(level)
                    }
                    .onEnded { _ in
                        shown = nil
                    })
            }
            .frame(height: 130)
            Button {
                if value > 0 {
                    before = value
                    BMKit.setVolume(0)
                } else {
                    BMKit.setVolume(max(0.05, before))
                }
            } label: {
                GlyphView(value <= 0 ? .volumeMute : value < 0.5 ? .volumeLow : .volumeHigh, size: 18)
                    .foregroundStyle(tint)
                    .frame(width: 36, height: 30)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel(value > 0 ? "静音" : "取消静音")
        }
        .padding(.vertical, 12)
        .frame(width: 52)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("volume.popup")
    }
}
