import SwiftUI

struct MeshPalette {
    let colors: [Color]

    private static func hex(_ value: UInt32) -> Color {
        Color(red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255,
              blue: Double(value & 0xFF) / 255)
    }

    private init(_ values: [UInt32]) {
        colors = values.map(Self.hex)
    }

    static let daily = MeshPalette([0x2A2C8C, 0x3F66FF, 0x7A4CFF,
                                    0x4655F2, 0x6C4BEE, 0xB24FDD,
                                    0x1C1A5A, 0x4A2B9C, 0xE0579C])
    static let radar = MeshPalette([0x0A4A66, 0x128BA6, 0x22C3A6,
                                    0x0D6A86, 0x18A39E, 0x5CDFB0,
                                    0x07364D, 0x0E7876, 0x2DB88A])
    static let roam = MeshPalette([0xA3224E, 0xE6445D, 0xFF8A4C,
                                   0xC73558, 0xF2675A, 0xFFB45E,
                                   0x76183F, 0xD43F5F, 0xFF996B])
    static let recent = MeshPalette([0x1E2330, 0x3A4357, 0x5D6984,
                                     0x283043, 0x4A5672, 0x7A86A1,
                                     0x161A23, 0x2D3445, 0x4D5872])
}

struct MeshBackdrop: View {
    let palette: MeshPalette
    var animated = true

    var body: some View {
        ZStack {
            if #available(iOS 18.0, *) {
                if animated {
                    TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
                        mesh(at: timeline.date.timeIntervalSinceReferenceDate)
                    }
                } else {
                    mesh(at: 0)
                }
            } else {
                glows
            }
            RadialGradient(colors: [.white.opacity(0.22), .clear], center: .topLeading, startRadius: 0,
                           endRadius: 180)
                .blendMode(.softLight)
            LinearGradient(colors: [.clear, .black.opacity(0.22)], startPoint: .center, endPoint: .bottom)
        }
    }

    @available(iOS 18.0, *)
    private func mesh(at time: Double) -> some View {
        let t = time * 0.18
        func wobble(_ phase: Double, _ reach: Double) -> Float {
            Float(sin(t + phase) * reach)
        }
        let points: [SIMD2<Float>] = [
            [0, 0], [0.5 + wobble(0.0, 0.06), 0], [1, 0],
            [0, 0.5 + wobble(1.7, 0.07)], [0.5 + wobble(2.9, 0.08), 0.5 + wobble(4.1, 0.08)],
            [1, 0.5 + wobble(5.3, 0.07)],
            [0, 1], [0.5 + wobble(3.6, 0.06), 1], [1, 1],
        ]
        return MeshGradient(width: 3, height: 3, points: points, colors: palette.colors, smoothsColors: true)
    }

    private var glows: some View {
        let c = palette.colors
        return ZStack {
            c[4]
            RadialGradient(colors: [c[0], c[0].opacity(0)], center: .topLeading, startRadius: 0, endRadius: 170)
            RadialGradient(colors: [c[2], c[2].opacity(0)], center: .topTrailing, startRadius: 0, endRadius: 170)
            RadialGradient(colors: [c[6], c[6].opacity(0)], center: .bottomLeading, startRadius: 0, endRadius: 170)
            RadialGradient(colors: [c[8], c[8].opacity(0)], center: .bottomTrailing, startRadius: 0, endRadius: 170)
            RadialGradient(colors: [c[5].opacity(0.8), c[5].opacity(0)], center: .trailing, startRadius: 0,
                           endRadius: 120)
        }
    }
}
