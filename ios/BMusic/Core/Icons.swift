import CoreText
import SwiftUI
import UIKit

struct Lucide: Hashable, Sendable {
    let code: UInt32

    init(_ code: UInt32) {
        self.code = code
    }

    var character: String {
        String(UnicodeScalar(code).map(Character.init) ?? " ")
    }

    static let fontName = "lucide"

    @MainActor static func register() {
        guard UIFont(name: fontName, size: 12) == nil,
              let provider = CGDataProvider(data: BMKit.iconFont() as CFData),
              let font = CGFont(provider) else {
            return
        }
        CTFontManagerRegisterGraphicsFont(font, nil)
    }

    @MainActor func image(size: CGFloat = 20) -> UIImage {
        let key = "\(code)-\(size)"
        if let cached = LucideCache.images[key] {
            return cached
        }
        let font = UIFont(name: Lucide.fontName, size: size) ?? .systemFont(ofSize: size)
        let text = character as NSString
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor.black]
        let bounds = text.size(withAttributes: attributes)
        let side = ceil(max(bounds.width, bounds.height, size))
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side))
        let image = renderer.image { _ in
            text.draw(at: CGPoint(x: (side - bounds.width) / 2, y: (side - bounds.height) / 2), withAttributes: attributes)
        }.withRenderingMode(.alwaysTemplate)
        LucideCache.images[key] = image
        return image
    }

    static let album = Lucide(0xe494)
    static let alertCircle = Lucide(0xe077)
    static let arrowDownToLine = Lucide(0xe455)
    static let arrowLeft = Lucide(0xe048)
    static let atSign = Lucide(0xe04e)
    static let audioLines = Lucide(0xe55a)
    static let audioWaveform = Lucide(0xe55b)
    static let badgeCheck = Lucide(0xe241)
    static let bell = Lucide(0xe059)
    static let bookmark = Lucide(0xe060)
    static let cake = Lucide(0xe344)
    static let calendarCheck = Lucide(0xe2b7)
    static let calendarSync = Lucide(0xe636)
    static let captions = Lucide(0xe3a4)
    static let check = Lucide(0xe06c)
    static let checkCircle = Lucide(0xe07c)
    static let chevronDown = Lucide(0xe06d)
    static let chevronLeft = Lucide(0xe06e)
    static let chevronRight = Lucide(0xe06f)
    static let chevronRightSmall = Lucide(0xe06f)
    static let chevronUp = Lucide(0xe070)
    static let circle = Lucide(0xe076)
    static let circlePlay = Lucide(0xe080)
    static let circlePlus = Lucide(0xe081)
    static let circleX = Lucide(0xe084)
    static let clapperboard = Lucide(0xe29b)
    static let close = Lucide(0xe1b2)
    static let cloud = Lucide(0xe088)
    static let cloudUpload = Lucide(0xe091)
    static let coins = Lucide(0xe097)
    static let comments = Lucide(0xe40d)
    static let compass = Lucide(0xe09b)
    static let copy = Lucide(0xe09e)
    static let crown = Lucide(0xe1d6)
    static let discover = Lucide(0xe09b)
    static let download = Lucide(0xe0b2)
    static let ear = Lucide(0xe382)
    static let edit = Lucide(0xe172)
    static let ellipsis = Lucide(0xe0b6)
    static let ellipsisVertical = Lucide(0xe0b7)
    static let external = Lucide(0xe0b9)
    static let eye = Lucide(0xe0ba)
    static let fileMusic = Lucide(0xe55e)
    static let fill = Lucide(0xe2e6)
    static let flame = Lucide(0xe0d2)
    static let folder = Lucide(0xe0d7)
    static let folderOpen = Lucide(0xe247)
    static let folderPlus = Lucide(0xe0d9)
    static let gauge = Lucide(0xe1bf)
    static let gift = Lucide(0xe0e1)
    static let globe = Lucide(0xe0e8)
    static let grip = Lucide(0xe0eb)
    static let hardDrive = Lucide(0xe0ed)
    static let headphones = Lucide(0xe0f1)
    static let heart = Lucide(0xe0f2)
    static let heartOff = Lucide(0xe295)
    static let heartPulse = Lucide(0xe36e)
    static let history = Lucide(0xe1f5)
    static let home = Lucide(0xe0f5)
    static let image = Lucide(0xe0f6)
    static let importIcon = Lucide(0xe22f)
    static let info = Lucide(0xe0f9)
    static let keyRound = Lucide(0xe4a3)
    static let keyboard = Lucide(0xe284)
    static let languages = Lucide(0xe0fe)
    static let layers = Lucide(0xe529)
    static let layoutGrid = Lucide(0xe0ff)
    static let link = Lucide(0xe102)
    static let list = Lucide(0xe106)
    static let listMusic = Lucide(0xe2e0)
    static let listOrdered = Lucide(0xe1d1)
    static let listPlus = Lucide(0xe23f)
    static let listVideo = Lucide(0xe2e2)
    static let locate = Lucide(0xe1db)
    static let lock = Lucide(0xe10b)
    static let logIn = Lucide(0xe10d)
    static let logOut = Lucide(0xe10e)
    static let lyrics = Lucide(0xe0cc)
    static let mail = Lucide(0xe10f)
    static let mapPin = Lucide(0xe111)
    static let mars = Lucide(0xe641)
    static let maximize2 = Lucide(0xe113)
    static let message = Lucide(0xe116)
    static let messageSquare = Lucide(0xe117)
    static let mic = Lucide(0xe118)
    static let minus = Lucide(0xe11c)
    static let monitor = Lucide(0xe11d)
    static let monitorSpeaker = Lucide(0xe210)
    static let moon = Lucide(0xe11e)
    static let music = Lucide(0xe122)
    static let mute = Lucide(0xe1ac)
    static let next = Lucide(0xe160)
    static let orbit = Lucide(0xe3e7)
    static let paintbrush = Lucide(0xe2e7)
    static let palette = Lucide(0xe1dd)
    static let paste = Lucide(0xe3e8)
    static let pause = Lucide(0xe12e)
    static let pencil = Lucide(0xe4f0)
    static let play = Lucide(0xe13c)
    static let plus = Lucide(0xe13d)
    static let podcast = Lucide(0xe1fa)
    static let previous = Lucide(0xe15f)
    static let radio = Lucide(0xe142)
    static let radioTower = Lucide(0xe404)
    static let refresh = Lucide(0xe145)
    static let repeatAll = Lucide(0xe146)
    static let repeatOne = Lucide(0xe1fd)
    static let replay = Lucide(0xe148)
    static let reply = Lucide(0xe22a)
    static let retry = Lucide(0xe149)
    static let scaling = Lucide(0xe2ec)
    static let scanLine = Lucide(0xe258)
    static let search = Lucide(0xe151)
    static let send = Lucide(0xe152)
    static let settings = Lucide(0xe154)
    static let share = Lucide(0xe155)
    static let shareTwo = Lucide(0xe156)
    static let shuffle = Lucide(0xe15e)
    static let singer = Lucide(0xe349)
    static let sliders = Lucide(0xe29a)
    static let smartphone = Lucide(0xe163)
    static let smile = Lucide(0xe164)
    static let sparkles = Lucide(0xe412)
    static let star = Lucide(0xe176)
    static let sun = Lucide(0xe178)
    static let thumbsDown = Lucide(0xe189)
    static let thumbsUp = Lucide(0xe18a)
    static let timer = Lucide(0xe1e0)
    static let trash = Lucide(0xe18e)
    static let trendingUp = Lucide(0xe191)
    static let tv = Lucide(0xe195)
    static let undo = Lucide(0xe148)
    static let upload = Lucide(0xe19e)
    static let user = Lucide(0xe19f)
    static let userCheck = Lucide(0xe1a0)
    static let userPen = Lucide(0xe5fc)
    static let userPlus = Lucide(0xe1a2)
    static let users = Lucide(0xe1a4)
    static let venus = Lucide(0xe645)
    static let video = Lucide(0xe1a5)
    static let volume = Lucide(0xe1ab)
    static let volumeLow = Lucide(0xe1aa)
    static let warning = Lucide(0xe193)
    static let wifiOff = Lucide(0xe1af)
    static let x = Lucide(0xe1b2)
    static let zap = Lucide(0xe1b4)}

@MainActor private enum LucideCache {
    static var images: [String: UIImage] = [:]
}

struct Icon: View {
    let glyph: Lucide
    var size: CGFloat = 20

    init(_ glyph: Lucide, size: CGFloat = 20) {
        self.glyph = glyph
        self.size = size
    }

    var body: some View {
        Text(glyph.character)
            .font(.custom(Lucide.fontName, fixedSize: size))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

extension Label where Title == Text, Icon == Image {
    @MainActor init(_ title: String, lucide: Lucide) {
        self.init {
            Text(title)
        } icon: {
            Image(uiImage: lucide.image())
        }
    }
}

struct LucideTitle: View {
    let title: String
    let icon: Lucide
    var size: CGFloat = 15

    init(_ title: String, lucide icon: Lucide, size: CGFloat = 15) {
        self.title = title
        self.icon = icon
        self.size = size
    }

    var body: some View {
        HStack(spacing: 6) {
            Icon(icon, size: size)
            Text(title)
                .lineLimit(1)
        }
    }
}

enum Glyph: String, CaseIterable {
    case heart, play, pause, previous, next, repeatAll, repeatOne, shuffle, listOrdered, listMusic, heartPulse, orbit
    case quality, captions, comment, ellipsis, headphones, thumbsDown, gauge, chevronDown, volumeHigh, volumeLow
    case volumeMute, languages, video, settings, search, download

    var source: String {
        switch self {
        case .heart:
            return #"<path d="M2 9.5a5.5 5.5 0 0 1 9.591-3.676.56.56 0 0 0 .818 0A5.49 5.49 0 0 1 22 9.5c0 2.29-1.5 4-3 5.5l-5.492 5.313a2 2 0 0 1-3 .019L5 15c-1.5-1.5-3-3.2-3-5.5"/>"#
        case .play:
            return #"<path d="M5 5a2 2 0 0 1 3.008-1.728l11.997 6.998a2 2 0 0 1 .003 3.458l-12 7A2 2 0 0 1 5 19z"/>"#
        case .pause:
            return #"<rect x="14" y="3" width="5" height="18" rx="1"/><rect x="5" y="3" width="5" height="18" rx="1"/>"#
        case .previous:
            return #"<path d="M17.971 4.285A2 2 0 0 1 21 6v12a2 2 0 0 1-3.029 1.715l-9.997-5.998a2 2 0 0 1-.003-3.432z"/><path d="M3 20V4"/>"#
        case .next:
            return #"<path d="M21 4v16"/><path d="M6.029 4.285A2 2 0 0 0 3 6v12a2 2 0 0 0 3.029 1.715l9.997-5.998a2 2 0 0 0 .003-3.432z"/>"#
        case .repeatAll:
            return #"<path d="m17 2 4 4-4 4"/><path d="M3 11v-1a4 4 0 0 1 4-4h14"/><path d="m7 22-4-4 4-4"/><path d="M21 13v1a4 4 0 0 1-4 4H3"/>"#
        case .repeatOne:
            return #"<path d="m17 2 4 4-4 4"/><path d="M3 11v-1a4 4 0 0 1 4-4h14"/><path d="m7 22-4-4 4-4"/><path d="M21 13v1a4 4 0 0 1-4 4H3"/><path d="M11 10h1v4"/>"#
        case .shuffle:
            return #"<path d="m18 14 4 4-4 4"/><path d="m18 2 4 4-4 4"/><path d="M2 18h1.973a4 4 0 0 0 3.3-1.7l5.454-8.6a4 4 0 0 1 3.3-1.7H22"/><path d="M2 6h1.972a4 4 0 0 1 3.6 2.2"/><path d="M22 18h-6.041a4 4 0 0 1-3.3-1.8l-.359-.45"/>"#
        case .listOrdered:
            return #"<path d="M11 5h10"/><path d="M11 12h10"/><path d="M11 19h10"/><path d="M4 4h1v5"/><path d="M4 9h2"/><path d="M6.5 20H3.4c0-1 2.6-1.925 2.6-3.5a1.5 1.5 0 0 0-2.6-1.02"/>"#
        case .listMusic:
            return #"<path d="M16 5H3"/><path d="M11 12H3"/><path d="M11 19H3"/><path d="M21 16V5"/><circle cx="18" cy="16" r="3"/>"#
        case .heartPulse:
            return #"<path d="M19 14c1.49-1.46 3-3.21 3-5.5A5.5 5.5 0 0 0 16.5 3c-1.76 0-3 .5-4.5 2-1.5-1.5-2.74-2-4.5-2A5.5 5.5 0 0 0 2 8.5c0 2.3 1.5 4.050 3 5.5l7 7Z"/><path d="M3.22 12H9.5l.5-1 2 4.5 2-7 1.5 3.5h5.27"/>"#
        case .orbit:
            return #"<circle cx="12" cy="12" r="3"/><circle cx="19" cy="5" r="2"/><circle cx="5" cy="19" r="2"/><path d="M10.4 21.9a10 10 0 0 0 9.941-15.416"/><path d="M13.5 2.1a10 10 0 0 0-9.841 15.416"/>"#
        case .quality:
            return #"<path d="M2 10v3"/><path d="M6 6v11"/><path d="M10 3v18"/><path d="M14 8v7"/><path d="M18 5v13"/><path d="M22 10v3"/>"#
        case .captions:
            return #"<rect width="18" height="14" x="3" y="5" rx="2" ry="2"/><path d="M7 15h4M15 15h2M7 11h2M13 11h4"/>"#
        case .comment:
            return #"<path d="M2.992 16.342a2 2 0 0 1 .094 1.167l-1.065 3.29a1 1 0 0 0 1.236 1.168l3.413-.998a2 2 0 0 1 1.099.092 10 10 0 1 0-4.777-4.719"/>"#
        case .ellipsis:
            return #"<circle cx="12" cy="12" r="1"/><circle cx="19" cy="12" r="1"/><circle cx="5" cy="12" r="1"/>"#
        case .headphones:
            return #"<path d="M3 14h3a2 2 0 0 1 2 2v3a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-7a9 9 0 0 1 18 0v7a2 2 0 0 1-2 2h-1a2 2 0 0 1-2-2v-3a2 2 0 0 1 2-2h3"/>"#
        case .thumbsDown:
            return #"<path d="M17 14V2"/><path d="M9 18.12 10 14H4.17a2 2 0 0 1-1.92-2.56l2.33-8A2 2 0 0 1 6.5 2H20a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2h-2.76a2 2 0 0 0-1.79 1.11L12 22a3.130 3.130 0 0 1-3-3.88Z"/>"#
        case .gauge:
            return #"<path d="m12 14 4-4"/><path d="M3.34 19a10 10 0 1 1 17.32 0"/>"#
        case .chevronDown:
            return #"<path d="m6 9 6 6 6-6"/>"#
        case .volumeHigh:
            return #"<path d="M11 4.702a.705.705 0 0 0-1.203-.498L6.413 7.587A1.4 1.4 0 0 1 5.416 8H3a1 1 0 0 0-1 1v6a1 1 0 0 0 1 1h2.416a1.4 1.4 0 0 1 .997.413l3.383 3.384A.705.705 0 0 0 11 19.298z"/><path d="M16 9a5 5 0 0 1 0 6"/><path d="M19.364 18.364a9 9 0 0 0 0-12.728"/>"#
        case .volumeLow:
            return #"<path d="M11 4.702a.705.705 0 0 0-1.203-.498L6.413 7.587A1.4 1.4 0 0 1 5.416 8H3a1 1 0 0 0-1 1v6a1 1 0 0 0 1 1h2.416a1.4 1.4 0 0 1 .997.413l3.383 3.384A.705.705 0 0 0 11 19.298z"/><path d="M16 9a5 5 0 0 1 0 6"/>"#
        case .volumeMute:
            return #"<path d="M11 4.702a.705.705 0 0 0-1.203-.498L6.413 7.587A1.4 1.4 0 0 1 5.416 8H3a1 1 0 0 0-1 1v6a1 1 0 0 0 1 1h2.416a1.4 1.4 0 0 1 .997.413l3.383 3.384A.705.705 0 0 0 11 19.298z"/><path d="m16.5 14.5 5-5"/><path d="m16.5 9.5 5 5"/>"#
        case .languages:
            return #"<path d="m5 8 6 6"/><path d="m4 14 6-6 2-3"/><path d="M2 5h12"/><path d="M7 2h1"/><path d="m22 22-5-10-5 10"/><path d="M14 18h6"/>"#
        case .video:
            return #"<path d="m16 13 5.223 3.482a.5.5 0 0 0 .777-.416V7.87a.5.5 0 0 0-.752-.432L16 10.5"/><rect x="2" y="6" width="14" height="12" rx="2"/>"#
        case .settings:
            return #"<path d="M9.671 4.136a2.34 2.34 0 0 1 4.659 0 2.34 2.34 0 0 0 3.319 1.915 2.34 2.34 0 0 1 2.33 4.033 2.34 2.34 0 0 0 0 3.831 2.34 2.34 0 0 1-2.33 4.033 2.34 2.34 0 0 0-3.319 1.915 2.34 2.34 0 0 1-4.659 0 2.34 2.34 0 0 0-3.32-1.915 2.34 2.34 0 0 1-2.33-4.033 2.34 2.34 0 0 0 0-3.831A2.34 2.34 0 0 1 6.35 6.051a2.34 2.34 0 0 0 3.319-1.915"/><circle cx="12" cy="12" r="3"/>"#
        case .search:
            return #"<path d="m21 21-4.34-4.34"/><circle cx="11" cy="11" r="8"/>"#
        case .download:
            return #"<path d="M12 15V3"/><path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><path d="m7 10 5 5 5-5"/>"#
        }
    }

    var path: Path {
        if let cached = GlyphCache.paths[self] {
            return cached
        }
        let parsed = SVGPath.parse(source)
        GlyphCache.paths[self] = parsed
        return parsed
    }
}

private enum GlyphCache {
    nonisolated(unsafe) static var paths: [Glyph: Path] = [:]
}

struct GlyphView: View {
    let glyph: Glyph
    var size: CGFloat = 22
    var filled = false
    var weight: CGFloat = 2

    init(_ glyph: Glyph, size: CGFloat = 22, filled: Bool = false, weight: CGFloat = 2) {
        self.glyph = glyph
        self.size = size
        self.filled = filled
        self.weight = weight
    }

    var body: some View {
        let scale = size / 24
        let shape = GlyphShape(path: glyph.path)
        ZStack {
            if filled {
                shape.fill()
            }
            shape.stroke(style: StrokeStyle(lineWidth: weight * scale, lineCap: .round, lineJoin: .round))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

private struct GlyphShape: Shape {
    let path: Path

    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width, rect.height) / 24
        return path.applying(CGAffineTransform(scaleX: scale, y: scale)
            .concatenating(CGAffineTransform(translationX: rect.minX, y: rect.minY)))
    }
}

enum SVGPath {
    static func parse(_ source: String) -> Path {
        var path = Path()
        let elements = source.components(separatedBy: "<").dropFirst()
        for element in elements {
            let attributes = attributesOf(element)
            if element.hasPrefix("path") {
                append(attributes["d"] ?? "", to: &path)
            } else if element.hasPrefix("rect") {
                let x = number(attributes["x"]), y = number(attributes["y"])
                let w = number(attributes["width"]), h = number(attributes["height"])
                let r = number(attributes["rx"] ?? attributes["ry"])
                path.addRoundedRect(in: CGRect(x: x, y: y, width: w, height: h),
                                    cornerSize: CGSize(width: r, height: r))
            } else if element.hasPrefix("circle") {
                let cx = number(attributes["cx"]), cy = number(attributes["cy"]), r = number(attributes["r"])
                path.addEllipse(in: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
            }
        }
        return path
    }

    private static func number(_ text: String?) -> CGFloat {
        CGFloat(Double(text ?? "") ?? 0)
    }

    private static func attributesOf(_ element: String) -> [String: String] {
        var out: [String: String] = [:]
        let scanner = element as NSString
        let pattern = try! NSRegularExpression(pattern: #"([a-z-]+)="([^"]*)""#)
        for match in pattern.matches(in: element, range: NSRange(location: 0, length: scanner.length)) {
            out[scanner.substring(with: match.range(at: 1))] = scanner.substring(with: match.range(at: 2))
        }
        return out
    }

    private enum Token {
        case command(Character)
        case value(CGFloat)
    }

    private static func tokens(_ d: String) -> [Token] {
        var out: [Token] = []
        var buffer = ""
        var seenDot = false
        var seenExponent = false
        func flush() {
            if !buffer.isEmpty, let value = Double(buffer) {
                out.append(.value(CGFloat(value)))
            }
            buffer = ""
            seenDot = false
            seenExponent = false
        }
        for ch in d {
            if ch.isLetter && ch != "e" && ch != "E" {
                flush()
                out.append(.command(ch))
            } else if ch == "-" || ch == "+" {
                if let last = buffer.last, last == "e" || last == "E" {
                    buffer.append(ch)
                } else {
                    flush()
                    buffer.append(ch)
                }
            } else if ch == "." {
                if seenDot {
                    flush()
                }
                buffer.append(ch)
                seenDot = true
            } else if ch == "e" || ch == "E" {
                buffer.append(ch)
                seenExponent = true
            } else if ch.isNumber {
                buffer.append(ch)
            } else {
                flush()
            }
        }
        flush()
        _ = seenExponent
        return out
    }

    private static func append(_ d: String, to path: inout Path) {
        let list = tokens(d)
        var index = 0
        var command: Character = "M"
        var current = CGPoint.zero
        var start = CGPoint.zero
        var lastControl: CGPoint?
        func next() -> CGFloat? {
            guard index < list.count, case .value(let v) = list[index] else {
                return nil
            }
            index += 1
            return v
        }
        while index < list.count {
            if case .command(let c) = list[index] {
                command = c
                index += 1
                if c == "z" || c == "Z" {
                    path.closeSubpath()
                    current = start
                    lastControl = nil
                    continue
                }
            }
            let relative = command.isLowercase
            let base = relative ? current : .zero
            switch command.uppercased() {
            case "M":
                guard let x = next(), let y = next() else { index += 1; continue }
                current = CGPoint(x: base.x + x, y: base.y + y)
                start = current
                path.move(to: current)
                command = relative ? "l" : "L"
                lastControl = nil
            case "L":
                guard let x = next(), let y = next() else { index += 1; continue }
                current = CGPoint(x: base.x + x, y: base.y + y)
                path.addLine(to: current)
                lastControl = nil
            case "H":
                guard let x = next() else { index += 1; continue }
                current = CGPoint(x: (relative ? current.x : 0) + x, y: current.y)
                path.addLine(to: current)
                lastControl = nil
            case "V":
                guard let y = next() else { index += 1; continue }
                current = CGPoint(x: current.x, y: (relative ? current.y : 0) + y)
                path.addLine(to: current)
                lastControl = nil
            case "C":
                guard let x1 = next(), let y1 = next(), let x2 = next(), let y2 = next(), let x = next(),
                      let y = next() else { index += 1; continue }
                let c1 = CGPoint(x: base.x + x1, y: base.y + y1)
                let c2 = CGPoint(x: base.x + x2, y: base.y + y2)
                current = CGPoint(x: base.x + x, y: base.y + y)
                path.addCurve(to: current, control1: c1, control2: c2)
                lastControl = c2
            case "S":
                guard let x2 = next(), let y2 = next(), let x = next(), let y = next() else { index += 1; continue }
                let c1 = lastControl.map { CGPoint(x: 2 * current.x - $0.x, y: 2 * current.y - $0.y) } ?? current
                let c2 = CGPoint(x: base.x + x2, y: base.y + y2)
                current = CGPoint(x: base.x + x, y: base.y + y)
                path.addCurve(to: current, control1: c1, control2: c2)
                lastControl = c2
            case "Q":
                guard let x1 = next(), let y1 = next(), let x = next(), let y = next() else { index += 1; continue }
                let c = CGPoint(x: base.x + x1, y: base.y + y1)
                current = CGPoint(x: base.x + x, y: base.y + y)
                path.addQuadCurve(to: current, control: c)
                lastControl = nil
            case "A":
                guard let rx = next(), let ry = next(), let rotation = next() else { index += 1; continue }
                guard let large = flag(list, &index), let sweep = flag(list, &index), let x = next(), let y = next()
                else { index += 1; continue }
                let end = CGPoint(x: base.x + x, y: base.y + y)
                arc(&path, from: current, to: end, rx: rx, ry: ry, rotation: rotation, large: large, sweep: sweep)
                current = end
                lastControl = nil
            default:
                index += 1
            }
        }
    }

    private static func flag(_ list: [Token], _ index: inout Int) -> Bool? {
        guard index < list.count, case .value(let v) = list[index] else {
            return nil
        }
        index += 1
        return v != 0
    }

    private static func arc(_ path: inout Path, from p0: CGPoint, to p1: CGPoint, rx: CGFloat, ry: CGFloat,
                            rotation: CGFloat, large: Bool, sweep: Bool) {
        var rx = abs(rx), ry = abs(ry)
        if rx == 0 || ry == 0 || p0 == p1 {
            path.addLine(to: p1)
            return
        }
        let phi = rotation * .pi / 180
        let cosPhi = cos(phi), sinPhi = sin(phi)
        let dx = (p0.x - p1.x) / 2, dy = (p0.y - p1.y) / 2
        let x1 = cosPhi * dx + sinPhi * dy
        let y1 = -sinPhi * dx + cosPhi * dy
        let lambda = (x1 * x1) / (rx * rx) + (y1 * y1) / (ry * ry)
        if lambda > 1 {
            rx *= sqrt(lambda)
            ry *= sqrt(lambda)
        }
        let numerator = rx * rx * ry * ry - rx * rx * y1 * y1 - ry * ry * x1 * x1
        let denominator = rx * rx * y1 * y1 + ry * ry * x1 * x1
        var factor = sqrt(max(0, numerator / denominator))
        if large == sweep {
            factor = -factor
        }
        let cx1 = factor * rx * y1 / ry
        let cy1 = -factor * ry * x1 / rx
        let cx = cosPhi * cx1 - sinPhi * cy1 + (p0.x + p1.x) / 2
        let cy = sinPhi * cx1 + cosPhi * cy1 + (p0.y + p1.y) / 2
        func angle(_ ux: CGFloat, _ uy: CGFloat, _ vx: CGFloat, _ vy: CGFloat) -> CGFloat {
            let sign: CGFloat = ux * vy - uy * vx < 0 ? -1 : 1
            let dot = (ux * vx + uy * vy) / (sqrt(ux * ux + uy * uy) * sqrt(vx * vx + vy * vy))
            return sign * acos(min(1, max(-1, dot)))
        }
        let theta1 = angle(1, 0, (x1 - cx1) / rx, (y1 - cy1) / ry)
        var delta = angle((x1 - cx1) / rx, (y1 - cy1) / ry, (-x1 - cx1) / rx, (-y1 - cy1) / ry)
        if !sweep && delta > 0 {
            delta -= 2 * .pi
        } else if sweep && delta < 0 {
            delta += 2 * .pi
        }
        let segments = Int(ceil(abs(delta) / (.pi / 2)))
        let step = delta / CGFloat(segments)
        let t = 4 / 3 * tan(step / 4)
        var theta = theta1
        for _ in 0..<segments {
            let cos1 = cos(theta), sin1 = sin(theta)
            let cos2 = cos(theta + step), sin2 = sin(theta + step)
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: cx + rx * cosPhi * x - ry * sinPhi * y, y: cy + rx * sinPhi * x + ry * cosPhi * y)
            }
            let c1 = point(cos1 - t * sin1, sin1 + t * cos1)
            let c2 = point(cos2 + t * sin2, sin2 - t * cos2)
            let end = point(cos2, sin2)
            path.addCurve(to: end, control1: c1, control2: c2)
            theta += step
        }
    }
}
