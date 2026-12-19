import SwiftUI

@available(iOS 26.0, *)
struct DockedAccessory: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement
    @State private var height: CGFloat = 0

    var body: some View {
        let inline = placement == .inline
        let inset: CGFloat = inline ? 4 : 6
        let side = height > 0 ? max(20, height - inset * 2) : (inline ? 28 : 36)
        if let state = app.player.value, let song = state.song {
            HStack(spacing: inline ? 4 : 6) {
                Button {
                    app.showingPlayer = true
                } label: {
                    HStack(spacing: 10) {
                        CoverImage(url: song.cover, size: 120, corner: side / 2)
                            .frame(width: side, height: side)
                            .clipShape(Circle())
                        VStack(alignment: .leading, spacing: 1) {
                            Text(song.name)
                                .font(.system(size: inline ? 13 : 14, weight: .semibold))
                                .foregroundStyle(theme.textPrimary)
                                .lineLimit(1)
                            if !inline {
                                Text(song.artists)
                                    .font(.system(size: 12))
                                    .foregroundStyle(theme.textMuted)
                                    .lineLimit(1)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(song.name)，\(song.artists)")
                .accessibilityHint("打开播放页")
                .accessibilityIdentifier("bar.open")
                if !inline && song.id > 0 {
                    GlyphButton(glyph: .heart, size: 19, filled: state.liked,
                                tint: state.liked ? theme.danger : theme.textSecondary,
                                label: state.liked ? "取消喜欢" : "喜欢", identifier: "bar.like") {
                        app.toggleLike(song)
                    }
                }
                RingToggle(state: state, diameter: inline ? 28 : 32)
                if !inline {
                    GlyphButton(glyph: .listMusic, size: 20, tint: theme.textSecondary, label: "播放列表",
                                identifier: "mini.queue") {
                        app.showingQueue = true
                    }
                }
            }
            .padding(.leading, inset)
            .padding(.trailing, inline ? 2 : 0)
            .frame(maxHeight: .infinity)
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.height
            } action: { value in
                height = value
            }
            .gesture(DragGesture(minimumDistance: 24).onEnded { value in
                if value.translation.height < -30 {
                    app.showingPlayer = true
                }
            })
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("miniPlayer")
        } else {
            HStack(spacing: 10) {
                Icon(.music, size: 18)
                    .foregroundStyle(theme.textMuted)
                Text("未在播放")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(theme.textMuted)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
        }
    }
}

private struct RingToggle: View {
    @Environment(\.theme) private var theme
    let state: PlayerState
    let diameter: CGFloat

    var body: some View {
        ZStack {
            TimelineView(.animation(minimumInterval: state.playing ? 1.0 / 30 : 0.5)) { _ in
                let duration = BMKit.duration()
                let fraction = duration > 0 ? min(1, max(0, BMKit.position() / duration)) : 0
                ZStack {
                    Circle()
                        .stroke(theme.divider, lineWidth: 2)
                    Circle()
                        .trim(from: 0, to: fraction)
                        .stroke(theme.accent, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                .frame(width: diameter, height: diameter)
            }
            .accessibilityHidden(true)
            if state.waiting {
                ProgressView()
                    .controlSize(.small)
                    .frame(width: diameter + 12, height: diameter + 12)
            } else {
                PlayToggle(playing: state.playing, size: diameter * 0.44, lineWidth: 1.8, tint: theme.textPrimary,
                           identifier: "mini.toggle")
                    .frame(width: diameter + 12, height: diameter + 12)
            }
        }
    }
}
