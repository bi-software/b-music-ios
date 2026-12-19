import SwiftUI

struct PlayerBar: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var tones = CoverToneCache.shared

    var body: some View {
        if let state = app.player.value, let song = state.song {
            let wide = sizeClass == .regular
            let tint = app.barTint ? tones.tones(for: song.cover)?.average : nil
            let docked = !wide
            let corner: CGFloat = docked ? 0 : 14
            VStack(spacing: 0) {
                ProgressBand()
                if wide {
                    WideBarRow(state: state, song: song)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                } else {
                    narrow(state, song)
                }
            }
            .background {
                ZStack {
                    Rectangle().fill(.ultraThinMaterial)
                    theme.toolbar
                    if let tint {
                        tint.color.opacity(0.32)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
            .overlay {
                if docked {
                    VStack {
                        theme.outline.frame(height: 0.5)
                        Spacer()
                    }
                } else {
                    RoundedRectangle(cornerRadius: corner, style: .continuous).stroke(theme.outline, lineWidth: 0.5)
                }
            }
            .shadow(color: .black.opacity(docked ? 0 : 0.22), radius: 14, y: 6)
            .padding(.horizontal, docked ? 0 : 8)
            .padding(.bottom, docked ? 0 : 6)
            .gesture(DragGesture(minimumDistance: 24).onEnded { value in
                if value.translation.height < -30 {
                    app.showingPlayer = true
                }
            })
            .task(id: song.cover) {
                await tones.load(song.cover)
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("miniPlayer")
        }
    }
}

private extension PlayerBar {
    func narrow(_ state: PlayerState, _ song: Song) -> some View {
        HStack(spacing: 10) {
            Button {
                app.showingPlayer = true
            } label: {
                HStack(spacing: 12) {
                    CoverImage(url: song.cover, size: 120, corner: 8)
                        .frame(width: 46, height: 46)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(song.name)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(theme.textPrimary)
                            .lineLimit(1)
                        Text(song.artists)
                            .font(.system(size: 13))
                            .foregroundStyle(theme.textMuted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityLabel("\(song.name)，\(song.artists)")
            .accessibilityHint("打开播放页")
            .accessibilityIdentifier("bar.open")
            if song.id > 0 {
                GlyphButton(glyph: .heart, size: 22, filled: state.liked,
                            tint: state.liked ? theme.danger : theme.textSecondary,
                            label: state.liked ? "取消喜欢" : "喜欢", identifier: "bar.like") {
                    app.toggleLike(song)
                }
            }
            Group {
                if state.waiting {
                    ProgressView()
                        .frame(width: 48, height: 48)
                } else {
                    PlayToggle(playing: state.playing, size: 26 * 1.15, lineWidth: 2,
                               tint: theme.textPrimary, identifier: "mini.toggle")
                }
            }
            GlyphButton(glyph: .listMusic, size: 24, tint: theme.textSecondary, label: "播放列表",
                        identifier: "mini.queue") {
                app.showingQueue = true
            }
        }
        .padding(.leading, 10)
        .padding(.trailing, 4)
        .padding(.vertical, 6)
    }
}

struct QualityMenu<Label: View>: View {
    let state: PlayerState
    @ViewBuilder var label: () -> Label

    var body: some View {
        Menu {
            ForEach(Array(state.qualities.enumerated()), id: \.offset) { index, quality in
                Button {
                    BMKit.setQuality(index)
                } label: {
                    if index == state.quality {
                        SwiftUI.Label(quality.name, lucide: .check)
                    } else {
                        Text(quality.allowed ? quality.name : "\(quality.name)（需要会员）")
                    }
                }
                .disabled(!quality.allowed)
            }
        } label: {
            label()
        }
        .accessibilityLabel("音质")
    }
}

struct SpeedMenu<Label: View>: View {
    let state: PlayerState
    @ViewBuilder var label: () -> Label

    var body: some View {
        Menu {
            ForEach([0.5, 0.75, 1.0, 1.25, 1.5, 2.0], id: \.self) { value in
                Button {
                    BMKit.setSpeed(value)
                } label: {
                    let text = value == 1 ? "正常" : String(format: "%gx", value)
                    if abs(value - state.speed) < 0.01 {
                        SwiftUI.Label(text, lucide: .check)
                    } else {
                        Text(text)
                    }
                }
            }
        } label: {
            label()
        }
        .accessibilityLabel("倍速播放")
    }
}

private struct ProgressBand: View {
    @Environment(\.theme) private var theme

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { _ in
            let duration = BMKit.duration()
            let fraction = duration > 0 ? min(1, max(0, BMKit.position() / duration)) : 0
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    theme.divider
                    theme.accent.frame(width: proxy.size.width * fraction)
                }
            }
            .frame(height: 3)
        }
        .accessibilityHidden(true)
    }
}
