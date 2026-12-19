import SwiftUI

struct LyricsPanel: View {
    @Environment(AppModel.self) private var app
    let state: LyricsState?
    var blankTap: (() -> Void)?
    var swipeBack: (() -> Void)?

    var body: some View {
        if let state, state.state == "ready", !state.lines.isEmpty {
            if app.lyricMotion && state.synced {
                MotionLyricsView(state: state)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        blankTap?()
                    }
                    .simultaneousGesture(swipe)
            } else {
                ScrollLyricsView(state: state, blankTap: blankTap, swipeBack: swipeBack)
            }
        } else {
            placeholder
                .contentShape(Rectangle())
                .onTapGesture {
                    blankTap?()
                }
                .simultaneousGesture(swipe)
        }
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 20).onEnded { value in
            let dx = value.translation.width
            if let swipeBack, dx > 70, abs(dx) > abs(value.translation.height) * 1.5 {
                withAnimation(.easeInOut(duration: 0.25)) {
                    swipeBack()
                }
            }
        }
    }

    private var placeholder: some View {
        let online = (app.player.value?.song?.id ?? 0) > 0
        let phase = state?.state ?? "loading"
        return VStack(spacing: 12) {
            switch phase {
            case "idle" where !online:
                Text("暂无歌词")
            case "loading", "idle":
                LyricsWaiting()
                    .accessibilityLabel("歌词加载中")
            case "instrumental":
                Text("纯音乐，请欣赏")
            case "failed":
                Text("歌词加载失败")
                Button("重试") {
                    BMKit.retryLyrics()
                }
                .buttonStyle(.bordered)
            default:
                Text("暂无歌词")
            }
        }
        .font(.title3)
        .foregroundStyle(.white.opacity(0.7))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("lyrics.placeholder")
    }
}

struct LyricsFeedModifier: ViewModifier {
    let lyrics: Live<LyricsState>
    @State private var revision: UInt = .max

    func body(content: Content) -> some View {
        content.task {
            while !Task.isCancelled {
                let now = BMKit.lyricsRevision()
                if now != revision || lyrics.value == nil {
                    revision = now
                    lyrics.refresh()
                }
                try? await Task.sleep(for: .milliseconds(250))
            }
        }
    }
}

struct LyricModeSwitch: View {
    @Environment(AppModel.self) private var app
    @Namespace private var pill

    private static let inset: CGFloat = 3
    private static let reach: CGFloat = 6

    var body: some View {
        HStack(spacing: 0) {
            segment("滚动", motion: false, identifier: "lyrics.mode.scroll")
            segment("动态", motion: true, identifier: "lyrics.mode.motion")
        }
        .padding(.horizontal, Self.inset)
        .background {
            Capsule()
                .fill(.white.opacity(0.12))
                .padding(.vertical, Self.reach - Self.inset)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("lyrics.mode")
    }

    private func segment(_ title: String, motion: Bool, identifier: String) -> some View {
        let on = app.lyricMotion == motion
        return Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                app.lyricMotion = motion
            }
        } label: {
            Text(title)
                .font(.system(size: 14, weight: on ? .semibold : .medium))
                .foregroundStyle(.white.opacity(on ? 0.95 : 0.55))
                .frame(width: 62, height: 30)
                .background {
                    if on {
                        Capsule()
                            .fill(.white.opacity(0.2))
                            .matchedGeometryEffect(id: "pill", in: pill)
                    }
                }
                .padding(.vertical, Self.reach)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(motion ? "动态歌词" : "滚动歌词")
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}
