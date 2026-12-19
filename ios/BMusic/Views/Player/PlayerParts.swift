import SwiftUI
import UIKit

extension PlayMode {
    var glyph: Glyph {
        switch self {
        case .order: return .listOrdered
        case .loop: return .repeatAll
        case .single: return .repeatOne
        case .shuffle: return .shuffle
        case .heart: return .heartPulse
        case .roam: return .orbit
        }
    }

    func next(signedIn: Bool) -> PlayMode {
        let next = PlayMode(rawValue: (rawValue + 1) % PlayMode.allCases.count) ?? .order
        if (next == .heart || next == .roam) && !signedIn {
            return .order
        }
        return next
    }
}

enum Clock {
    static func text(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds > 0 else {
            return "00:00"
        }
        let total = Int(seconds.rounded(.down))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}

struct GlyphButton: View {
    let glyph: Glyph
    var size: CGFloat = 24
    var filled = false
    var tint: Color? = nil
    let label: String
    var identifier: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            GlyphView(glyph, size: size, filled: filled)
                .foregroundStyle(tint ?? Color.primary)
                .frame(width: size + 20, height: size + 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier ?? "")
    }
}

struct PlayToggle: View {
    let playing: Bool
    var size: CGFloat
    var lineWidth: CGFloat
    var tint: Color
    var identifier: String

    var body: some View {
        Button {
            BMKit.toggle()
        } label: {
            PlayPauseShape(t: playing ? 0 : 1)
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
                .frame(width: size, height: size)
                .animation(.approach(14), value: playing)
                .frame(width: size + 20, height: size + 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(playing ? "暂停" : "播放")
        .accessibilityIdentifier(identifier)
    }
}

struct PlayPauseShape: Shape {
    var t: CGFloat

    var animatableData: CGFloat {
        get { t }
        set { t = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let unit = min(rect.width, rect.height) / 24
        let originX = rect.midX - 12 * unit
        let originY = rect.midY - 12 * unit
        let f = min(1, max(0, t))
        func mix(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * f }
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: originX + x * unit, y: originY + y * unit) }
        var path = Path()
        path.move(to: point(mix(8, 5.5), mix(5, 4.5)))
        path.addLine(to: point(mix(8, 5.5), mix(19, 19.5)))
        path.move(to: point(mix(16, 5.5), mix(5, 4.5)))
        path.addLine(to: point(mix(16, 18.5), 12))
        path.addLine(to: point(mix(16, 5.5), mix(19, 19.5)))
        return path
    }
}

struct ExponentialApproach: CustomAnimation {
    var speed: Double

    func animate<V: VectorArithmetic>(value: V, time: TimeInterval, context: inout AnimationContext<V>) -> V? {
        let remaining = exp(-speed * time)
        if remaining < 0.0005 {
            return nil
        }
        return value.scaled(by: 1 - remaining)
    }
}

extension Animation {
    static func approach(_ speed: Double = 16) -> Animation {
        Animation(ExponentialApproach(speed: speed))
    }
}

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.55 : 1)
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct TransportControls: View {
    @Environment(AppModel.self) private var app
    let state: PlayerState
    var icon: CGFloat = 24
    var play: CGFloat = 30
    var spacing: CGFloat = 18
    var rest: Color = .primary
    var showMode = true
    var showQueue = true
    var scope = "player"

    var body: some View {
        HStack(spacing: spacing) {
            if showMode {
                GlyphButton(glyph: state.playMode.glyph, size: icon, tint: rest, label: state.playMode.title,
                            identifier: "\(scope).mode") {
                    let next = state.playMode.next(signedIn: app.signedIn)
                    BMKit.setMode(next.rawValue)
                    app.say(next.title)
                }
                .contextMenu {
                    ForEach(PlayMode.allCases, id: \.self) { mode in
                        Button {
                            if (mode == .heart || mode == .roam) && !app.requireSignIn() {
                                return
                            }
                            BMKit.setMode(mode.rawValue)
                        } label: {
                            if mode == state.playMode {
                                Label(mode.title, lucide: .check)
                            } else {
                                Text(mode.title)
                            }
                        }
                    }
                }
            }
            GlyphButton(glyph: .previous, size: icon, tint: rest, label: "上一首", identifier: "\(scope).previous") {
                BMKit.previous()
            }
            Group {
                if state.waiting {
                    ProgressView()
                        .tint(rest)
                        .frame(width: play + 20, height: play + 20)
                } else {
                    PlayToggle(playing: state.playing, size: play * 1.15, lineWidth: 2 * icon / 24, tint: rest,
                               identifier: "\(scope).toggle")
                }
            }
            GlyphButton(glyph: .next, size: icon, tint: rest, label: "下一首", identifier: "\(scope).next") {
                BMKit.next()
            }
            if showQueue {
                GlyphButton(glyph: .listMusic, size: icon, tint: rest, label: "播放列表", identifier: "\(scope).queue") {
                    app.showingQueue = true
                }
            }
        }
    }
}

struct SeekBand: View {
    var height: CGFloat = 5
    var fill: Color
    var track: Color
    var showClock = true
    var clockColor: Color = .secondary
    @State private var dragging: Double?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { _ in
            let duration = max(BMKit.duration(), 0)
            let position = dragging.map { $0 * duration } ?? min(BMKit.position(), duration)
            let fraction = duration > 0 ? position / duration : 0
            VStack(spacing: 6) {
                GeometryReader { proxy in
                    let thick = dragging == nil ? height : height + 3
                    ZStack(alignment: .leading) {
                        Capsule().fill(track)
                        Capsule().fill(fill).frame(width: max(thick, proxy.size.width * fraction))
                    }
                    .frame(height: thick)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { value in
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
                .frame(height: 22)
                if showClock {
                    HStack {
                        Text(Clock.text(position))
                        Spacer()
                        Text(Clock.text(duration))
                    }
                    .font(.system(size: 12, weight: .medium).monospacedDigit())
                    .foregroundStyle(clockColor)
                }
            }
            .accessibilityElement()
            .accessibilityLabel("播放进度")
            .accessibilityValue("\(Clock.text(position)) / \(Clock.text(duration))")
            .accessibilityAdjustableAction { direction in
                let step = direction == .increment ? 10.0 : -10.0
                BMKit.seek(max(0, min(duration, BMKit.position() + step)))
            }
            .accessibilityIdentifier("player.scrubber")
        }
    }
}

struct CoverTones: Equatable {
    var average: RGBA
    var blobs: [RGBA]

    static let neutral = CoverTones(average: RGBA(r: 60, g: 60, b: 70),
                                    blobs: [RGBA(r: 70, g: 80, b: 120), RGBA(r: 110, g: 70, b: 110),
                                            RGBA(r: 50, g: 90, b: 110)])

    static func of(_ image: UIImage) -> CoverTones {
        guard let cg = image.cgImage else {
            return .neutral
        }
        let side = 3
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: side, height: side, bitsPerComponent: 8,
                                          bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
                return false
            }
            context.interpolationQuality = .medium
            context.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard drawn else {
            return .neutral
        }
        func pixel(_ x: Int, _ y: Int) -> RGBA {
            let i = (y * side + x) * 4
            return RGBA(r: Double(pixels[i]), g: Double(pixels[i + 1]), b: Double(pixels[i + 2]))
        }
        var r = 0.0, g = 0.0, b = 0.0
        for y in 0..<side {
            for x in 0..<side {
                let p = pixel(x, y)
                r += p.r
                g += p.g
                b += p.b
            }
        }
        let count = Double(side * side)
        return CoverTones(average: RGBA(r: r / count, g: g / count, b: b / count),
                          blobs: [pixel(0, 0), pixel(2, 1), pixel(1, 2)])
    }
}

@MainActor
@Observable
final class CoverToneCache {
    static let shared = CoverToneCache()
    private var tones: [String: CoverTones] = [:]

    func tones(for cover: String) -> CoverTones? {
        tones[cover]
    }

    func load(_ cover: String) async {
        guard tones[cover] == nil, let url = Covers.url(cover, size: 120),
              let image = await ImageLoader.shared.load(url) else {
            return
        }
        tones[cover] = CoverTones.of(image)
    }
}

struct BlobBackdrop: View {
    let cover: String
    var animate = true
    @State private var cache = CoverToneCache.shared

    var body: some View {
        let tones = cache.tones(for: cover) ?? .neutral
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !animate)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            Canvas { canvas, size in
                canvas.fill(Path(CGRect(origin: .zero, size: size)), with: .color(tones.average.scaled(0.35).color))
                let spots: [(Double, Double, Double, Double)] = [(0.22, 0.24, 0.95, 0.13), (0.78, 0.4, 0.85, 0.11),
                                                                 (0.42, 0.82, 0.9, 0.09)]
                for (index, spot) in spots.enumerated() {
                    let tone = tones.blobs[index % tones.blobs.count]
                    let phase = t * spot.3 + Double(index) * 2.1
                    let x = (spot.0 + 0.08 * sin(phase)) * size.width
                    let y = (spot.1 + 0.06 * cos(phase * 1.3)) * size.height
                    let radius = spot.2 * max(size.width, size.height) * 0.6
                    let rect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
                    canvas.fill(Path(ellipseIn: rect),
                                with: .radialGradient(Gradient(colors: [tone.color.opacity(0.85), tone.color.opacity(0)]),
                                                      center: CGPoint(x: x, y: y), startRadius: 0, endRadius: radius))
                }
            }
            .blur(radius: 40)
        }
        .overlay(Color.black.opacity(0.35))
        .ignoresSafeArea()
        .task(id: cover) {
            await cache.load(cover)
        }
        .animation(.easeInOut(duration: 0.8), value: tones)
    }
}
