import CoreText
import SwiftUI
import UIKit

struct MotionLyricsView: View {
    @Environment(AppModel.self) private var app
    let state: LyricsState
    @State private var engine = MotionEngine()

    var body: some View {
        let title = app.player.value?.song?.name ?? ""
        let translation = app.lyricTranslation
        let font = app.motionFont
        TimelineView(.animation) { timeline in
            Canvas(rendersAsynchronously: false) { context, size in
                engine.draw(in: context, size: size, at: timeline.date,
                            feed: MotionFeed(state: state, title: title, translation: translation, font: font))
            }
        }
        .accessibilityElement()
        .accessibilityLabel(currentLine)
        .accessibilityIdentifier("lyrics.motion")
        .onDisappear {
            engine.reset()
        }
    }

    private var currentLine: String {
        guard let index = state.lineIndex(at: Int(LyricClock.milliseconds())) else {
            return "动态歌词"
        }
        return state.lines[index].text
    }
}

struct MotionFeed {
    let state: LyricsState
    let title: String
    let translation: Bool
    let font: LyricFont
}

final class LyricGlyphs {
    struct Entry {
        let path: Path
        let width: Double
        let bitmap: Bool
    }

    static let reference: Double = 100

    private var entries: [String: Entry] = [:]
    private(set) var font: UIFont
    let note: Bool

    init(font: UIFont, note: Bool) {
        self.font = font
        self.note = note
    }

    var capHeight: Double { Double(font.capHeight) }
    var descent: Double { -Double(font.descender) }

    func entry(_ text: String) -> Entry {
        if let found = entries[text] {
            return found
        }
        let made = outline(text)
        if entries.count > 4000 {
            entries.removeAll()
        }
        entries[text] = made
        return made
    }

    func width(_ text: String, size: Double) -> Double {
        entry(text).width * size / LyricGlyphs.reference
    }

    private func outline(_ text: String) -> Entry {
        let attributed = NSAttributedString(string: text, attributes: [.font: font])
        let line = CTLineCreateWithAttributedString(attributed)
        let width = Double(CTLineGetTypographicBounds(line, nil, nil, nil))
        let path = CGMutablePath()
        var bitmap = false
        let runs = CTLineGetGlyphRuns(line) as? [CTRun] ?? []
        for run in runs {
            let attributes = CTRunGetAttributes(run) as NSDictionary
            let runFont = attributes[kCTFontAttributeName] as! CTFont
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &glyphs)
            CTRunGetPositions(run, CFRange(location: 0, length: 0), &positions)
            for index in 0..<count {
                if let glyph = CTFontCreatePathForGlyph(runFont, glyphs[index], nil) {
                    let place = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: positions[index].x,
                                                  ty: -positions[index].y)
                    path.addPath(glyph, transform: place)
                } else {
                    var glyph = glyphs[index]
                    var box = CGRect.zero
                    CTFontGetBoundingRectsForGlyphs(runFont, .default, &glyph, &box, 1)
                    bitmap = bitmap || !box.isEmpty
                }
            }
        }
        return Entry(path: Path(path), width: width, bitmap: bitmap)
    }
}

private enum K {
    static let leadMs = 360.0
    static let stageY = 0.48
    static let baseRatio = 0.062
    static let baseMin = 30.0
    static let baseMax = 76.0
    static let fill = 0.8
    static let row = 1.26
    static let maxRows = 3
    static let shrink = 0.9
    static let minShrink = 0.6
    static let shortBoost = 1.3
    static let shortFill = 0.7
    static let cascadeBoost = 1.3
    static let cascadeRow = 1.14
    static let cascadeSpan = 0.42
    static let cascadeUnit = 0.5
    static let cascadeUnits = 4
    static let cascadeChars = 24
    static let soloBoost = 1.6
    static let soloFill = 0.72
    static let soloMin = 2
    static let soloMax = 5
    static let soloPace = 340.0
    static let soloOut = 90.0
    static let balanceSteps = 12
    static let revealLead = 70.0
    static let sungTone = 0.88
    static let afterglow = 320.0
    static let longNoteMs = 1000
    static let longNoteChars = 7
    static let assembleMs = 420
    static let assembleMin = 4
    static let assembleMax = 12
    static let assembleLead = 140.0
    static let assembleSpreadX = 1.5
    static let assembleSpreadY = 1.0
    static let push = 0.07
    static let drift = 0.05
    static let follow = 0.3
    static let cascadeFollow = 0.45
    static let punchGain = 1.16
    static let punchPull = 0.4
    static let punchShare = 0.7
    static let punchPushMin = 600.0
    static let punchPushMax = 1300.0
    static let punchIn = 280.0
    static let punchOut = 450.0
    static let punchDim = 0.4
    static let glow = 0.14
    static let holdEdge = 0.12
    static let holdSpread = 0.2
    static let holdWide = 1.1
    static let holdGrow = 0.03
    static let holdCrest = 0.1
    static let holdRise = 0.02
    static let holdLift = 0.06
    static let echoRatio = 0.56
    static let echoGap = 0.42
    static let echoTone = 0.8
    static let echoRest = 0.5
    static let echoPop = 0.22
    static let echoIn = 170.0
    static let echoSettle = 380.0
    static let echoHold = 500.0
    static let echoOut = 420.0
    static let echoMs = 400
    static let enterTime = 0.3
    static let travelTime = 0.9
    static let travelCurve = 1.25
    static let fadeTime = 0.4
    static let clearGap = 0.75
    static let clearPad = 0.15
    static let edgeReach = 16.0
    static let edgeBand = 0.13
    static let panRoom = 0.7
    static let stepMin = 0.3
    static let stepMax = 0.9
    static let pitchStep = 2.5
    static let pitchLeast = 1200.0
    static let trailTone = 0.3
    static let trailMax = 3
    static let overlapLead = 160.0
    static let extraRatio = 0.46
    static let extraMin = 15.0
    static let extraMax = 24.0
    static let extraRow = 1.45
    static let extraTone = 0.62
    static let echoNoteRatio = 0.82
    static let echoNoteMin = 12.0
    static let echoNoteTone = 0.52
    static let echoSectionGap = 0.45
    static let echoNoteGap = 0.08
    static let barCount = 5
    static let barWide = 0.2
    static let barGap = 0.27
    static let barTall = 2.3
    static let barSound = 0.66
    static let barKick = 0.42
    static let barIdle = 0.04
    static let barHop = 0.1
    static let barDim = 0.55
    static let barRise = 26.0
    static let barFall = 7.0
    static let kickFall = 6.0
    static let overlapMs = 250.0
    static let tempoBase = 380.0
    static let tempoMin = 0.35
    static let fastPace = 280.0
    static let fastLine = 1600
    static let rushLine = 2600.0
    static let rushMin = 0.55
    static let calmLine = 3000.0
    static let calmMin = 0.3
    static let titleMin = 2
    static let unitParts = 6
    static let unitLetters = 16
    static let punchSafe = 0.86
    static let leadMax = 460.0
    static let noteIn = 450.0
    static let synthMin = 90.0
    static let synthMax = 320.0
    static let synthShare = 0.75
    static let voiceNear = 0.1
    static let voiceFar = 0.24
    static let sharedSize = 0.84
    static let sharedWidth = 0.52
    static let stackUp = 0.2
    static let stackDown = 0.17
    static let stackTall = 0.44
    static let sameLineMs = 400
    static let bands = 5
}

private enum Layout { case block, cascade, solo }
private enum Enter: Int { case cut, fade, rise, grow, shrink, slide, type, track }
private enum Leave { case tilt, pan }
private enum Move: Int { case push, pull, drift, still }

private let calmEnters: [Enter] = [.fade, .cut, .rise, .type]
private let quickEnters: [Enter] = [.cut, .fade, .rise]
private let routes: [Leave] = [.tilt, .pan, .tilt, .tilt]
private let enterZooms: [Double] = [0.84, 1.0, 1.14]

private struct Letter {
    var text: String
    var x = 0.0
    var dx = 0.0
    var dy = 0.0
    var w = 0.0
}

private struct Word {
    var text: String
    var x = 0.0
    var base = 0.0
    var width = 0.0
    var fit = 0.0
    var size = 0.0
    var start = 0
    var duration = 0
    var segment = 0
    var appear = 0
    var until = 0
    var punchFrom = 0
    var punchTo = 0
    var spanX = 0.0
    var spanFit = 0.0
    var glue = false
    var joined = false
    var title = false
    var emphasis = false
    var held = false
    var anchor = 0.5
    var scatter = false
    var enter = Enter.rise
    var letters: [Letter] = []
}

private struct Note {
    var text: String
    var x = 0.0
    var base = 0.0
    var size = 0.0
    var tone = K.extraTone
    var start = 0
}

private struct Echo {
    var text: String
    var x = 0.0
    var base = 0.0
    var size = 0.0
    var width = 0.0
    var advance = 0.0
    var start = 0
    var duration = 0
}

private struct Segment {
    var start = 0
    var end = 0
    var width = 0.0
}

private struct Vec {
    var x = 0.0
    var y = 0.0
}

private struct Shot {
    var line = -1
    var start = 0
    var duration = 0
    var interlude = false
    var layout = Layout.block
    var leave = Leave.tilt
    var way = 1.0
    var at = Vec()
    var span = 1.0
    var shade = 1.0
    var shadeFrom = 1.0
    var shadeTo = 1.0
    var move = Move.push
    var side = 1.0
    var entry = 1.0
    var size = 0.0
    var width = 0.0
    var height = 0.0
    var bottom = 0.0
    var words: [Word] = []
    var segments: [Segment] = []
    var notes: [Note] = []
    var echoes: [Echo] = []
    var cx = 0.0
    var cy = 0.0
    var zoom = 1.0
    var age = 0.0
    var gone = 0.0
    var placed = false
    var voice = 0
    var shared = false
    var tempo = 1.0
    var rush = 1.0
    var px = 0.0
    var py = 0.0
    var below = false
}

private struct Unit {
    var first = 0
    var last = 0
    var width = 0.0
    var fit = 0.0
}

private struct Lens {
    var ox = 0.0
    var oy = 0.0
    var cx = 0.0
    var cy = 0.0
    var zoom = 1.0

    func x(_ world: Double) -> Double { ox + (world - cx) * zoom }
    func y(_ world: Double) -> Double { oy + (world - cy) * zoom }
}

private struct Pose {
    var alpha = 1.0
    var dx = 0.0
    var dy = 0.0
    var scale = 1.0
    var spacing = 0.0
    var shown = -1
}

private struct Swell {
    var shift = 0.0
    var scale = 1.0
    var lift = 0.0
    var glow = 0.0
}

private struct Aim {
    var x = 0.0
    var y = 0.0
    var zoom = 1.0
    var urgency = 0.0
}

private struct Spot {
    var x = 0.0
    var y = 0.0
    var w = 0.0
    var h = 0.0
}

private struct Box {
    var left = 0.0
    var top = 0.0
    var right = 0.0
    var bottom = 0.0
}

private func clamp(_ value: Double, _ low: Double, _ high: Double) -> Double {
    min(max(value, low), high)
}

private func smooth(_ value: Double) -> Double {
    let t = clamp(value, 0, 1)
    return t * t * (3 - 2 * t)
}

private func easeOut(_ value: Double) -> Double {
    let t = clamp(value, 0, 1)
    let inverse = 1 - t
    return 1 - inverse * inverse * inverse
}

private func mix(_ a: Double, _ b: Double, _ t: Double) -> Double {
    a + (b - a) * t
}

private func follow(_ value: Double, _ target: Double, _ speed: Double, _ dt: Double) -> Double {
    target + (value - target) * exp(-speed * dt)
}

private func scramble(_ input: UInt32) -> UInt32 {
    var value = input
    value ^= value >> 16
    value = value &* 0x7FEB_352D
    value ^= value >> 15
    value = value &* 0x846C_A68B
    value ^= value >> 16
    return value
}

private func signedUnit(_ seed: UInt32) -> Double {
    Double(scramble(seed) & 0xFFFF) / 32767.5 - 1
}

private func isWide(_ scalar: Unicode.Scalar) -> Bool {
    let c = scalar.value
    return (c >= 0x2E80 && c <= 0x9FFF) || (c >= 0xAC00 && c <= 0xD7AF) || (c >= 0xF900 && c <= 0xFAFF)
        || (c >= 0xFF00 && c <= 0xFFEF) || (c >= 0x20000 && c <= 0x2FA1F)
}

private func startsWide(_ text: String) -> Bool {
    text.unicodeScalars.first.map(isWide) ?? false
}

private func trimmedRight(_ text: String) -> String {
    var end = text.endIndex
    while end > text.startIndex, text[text.index(before: end)] == " " {
        end = text.index(before: end)
    }
    return String(text[..<end])
}

private func characters(_ text: String) -> [String] {
    text.map(String.init)
}

private func letterCount(_ text: String) -> Int {
    trimmedRight(text).count
}

private func pieces(_ text: String) -> [String] {
    var out: [String] = []
    var piece = ""
    func flush() {
        if !piece.isEmpty {
            out.append(piece)
            piece = ""
        }
    }
    for character in text {
        let scalar = character.unicodeScalars.first!
        if character == " " {
            piece.append(character)
            flush()
        } else if isWide(scalar) {
            flush()
            piece = String(character)
            flush()
        } else {
            piece.append(character)
        }
    }
    flush()
    return out
}

private func unwrap(_ words: inout [LyricWord]) {
    guard !words.isEmpty else {
        return
    }
    let head = words[0].text
    let tail = trimmedRight(words[words.count - 1].text)
    let opens = head.hasPrefix("(") || head.hasPrefix("（")
    let closes = tail.hasSuffix(")") || tail.hasSuffix("）")
    guard opens, closes else {
        return
    }
    words[words.count - 1].text = String(tail.dropLast())
    words[0].text = String(words[0].text.dropFirst())
}

private func plainLetters(_ text: String) -> Bool {
    var letters = 0
    for byte in trimmedRight(text).utf8 {
        if byte >= 0x80 {
            return false
        }
        if (byte >= 65 && byte <= 90) || (byte >= 97 && byte <= 122) {
            letters += 1
        }
    }
    return letters >= K.assembleMin
}

private func longNote(_ word: Word) -> Bool {
    guard word.duration >= K.longNoteMs else {
        return false
    }
    let count = letterCount(word.text)
    return count > 0 && count <= K.longNoteChars
}

private let skippedMarks: Set<UInt32> = [0x2019, 0x2018, 0xFF0C, 0x3002, 0xFF01, 0xFF1F, 0x3001, 0x2026, 0x2014,
                                         0x00B7, 0x300A, 0x300B, 0x201C, 0x201D, 0x3000]

private func plainKey(_ text: String) -> [Unicode.Scalar] {
    var out: [Unicode.Scalar] = []
    for scalar in text.unicodeScalars {
        if scalar.isASCII {
            let value = scalar.value
            let digit = value >= 48 && value <= 57
            let upper = value >= 65 && value <= 90
            let lower = value >= 97 && value <= 122
            if digit || lower {
                out.append(scalar)
            } else if upper {
                out.append(Unicode.Scalar(value + 32)!)
            }
            continue
        }
        if !skippedMarks.contains(scalar.value) {
            out.append(scalar)
        }
    }
    return out
}

final class MotionEngine {
    private var lines: [LyricLine] = []
    private var title = ""
    private var lyricCache: LyricGlyphs?
    private var noteCache: LyricGlyphs?
    private var cachedFont: LyricFont?
    private var cachedGeneration = -1

    private var current = Shot()
    private var partner = Shot()
    private var outgoing = Shot()
    private var builtRevision = UInt.max
    private var builtSong: Int64 = 0
    private var builtWidth = -1.0
    private var builtHeight = -1.0
    private var builtTranslation = true
    private var builtFonts = 0
    private var fonts = 0
    private var clock = 0.0
    private var rig = Vec()
    private var rigFrom = Vec()
    private var travel = 1.0
    private var travelTime = 1.0
    private var trail: [Shot] = []
    private var lastStep = Vec()
    private var heading = 1.0
    private var retrace = false
    private var sungStart = 0
    private var sungSpan = 0
    private var bars = [Double](repeating: 0, count: K.bands)
    private var kick = 0.0
    private var beatSeen: UInt32 = 0
    private var lastDate: Date?
    private var duetRevision = UInt.max
    private var duet = false
    private var revision: UInt = 0

    private var painter: GraphicsContext?

    func reset() {
        current = Shot()
        partner = Shot()
        outgoing = Shot()
        trail.removeAll()
        lastStep = Vec()
        heading = 1
        retrace = false
        sungSpan = 0
        rig = Vec()
        rigFrom = Vec()
        travel = 1
        builtRevision = .max
        builtSong = 0
        lastDate = nil
    }

    private func prepareFonts(_ font: LyricFont) {
        let generation = MainActor.assumeIsolated { LyricFont.generation }
        guard font != cachedFont || generation != cachedGeneration || lyricCache == nil else {
            return
        }
        cachedFont = font
        cachedGeneration = generation
        lyricCache = LyricGlyphs(font: font.motionFont(size: LyricGlyphs.reference), note: false)
        let noteFont = font == .standard
            ? UIFont.systemFont(ofSize: LyricGlyphs.reference, weight: .medium)
            : font.motionFont(size: LyricGlyphs.reference)
        noteCache = LyricGlyphs(font: noteFont, note: true)
        fonts += 1
    }

    private func width(_ text: String, _ size: Double, note: Bool = false) -> Double {
        (note ? noteCache : lyricCache)!.width(text, size: size)
    }

    private func lineBaseline(_ rowH: Double, _ size: Double, note: Bool = false) -> Double {
        let cache = (note ? noteCache : lyricCache)!
        return rowH * 0.5 + cache.capHeight * size / LyricGlyphs.reference * 0.5
    }

    private func wrap(_ text: String, size: Double, room: Double) -> [String] {
        var tokens: [String] = []
        var token = ""
        for character in text {
            let wide = character.unicodeScalars.first.map(isWide) ?? false
            if character == " " {
                if !token.isEmpty && token.last != " " {
                    tokens.append(token)
                    token = ""
                }
                token.append(character)
            } else if wide {
                if !token.isEmpty {
                    tokens.append(token)
                }
                tokens.append(String(character))
                token = ""
            } else {
                if token.last == " " {
                    tokens.append(token)
                    token = ""
                }
                token.append(character)
            }
        }
        if !token.isEmpty {
            tokens.append(token)
        }
        var rows: [String] = []
        var row = ""
        for token in tokens {
            let next = row + token
            if !row.isEmpty && width(trimmedRight(next), size, note: true) > room {
                rows.append(trimmedRight(row))
                row = token.first == " " ? "" : token
            } else {
                row = next
            }
        }
        if !trimmedRight(row).isEmpty {
            rows.append(trimmedRight(row))
        }
        return rows
    }

    private func measure(_ words: inout [Word], _ size: Double) {
        for index in words.indices {
            words[index].size = size
            words[index].width = width(words[index].text, size)
            words[index].fit = width(trimmedRight(words[index].text), size)
        }
    }

    private func unitsOf(_ words: [Word], phrases: Bool) -> [Unit] {
        var units: [Unit] = []
        var unit = Unit()
        var open = false
        for index in words.indices {
            if !open {
                unit = Unit()
                unit.first = index
                open = true
            }
            unit.fit = unit.width + words[index].fit
            unit.width += words[index].width
            unit.last = index
            let text = words[index].text
            var ends = index + 1 == words.count
            if !ends && !words[index].glue {
                ends = text.last == " " || (!phrases && index - unit.first + 1 >= K.unitParts)
                    || (!phrases && (startsWide(text) || startsWide(words[index + 1].text)))
            }
            if ends {
                units.append(unit)
                open = false
            }
        }
        return units
    }

    private func breaks(_ units: [Unit], _ width: Double) -> [Int] {
        var starts: [Int] = []
        var x = 0.0
        for index in units.indices {
            if starts.isEmpty || (x > 0 && x + units[index].fit > width) {
                starts.append(index)
                x = 0
            }
            x += units[index].width
        }
        return starts
    }

    private func balanced(_ units: [Unit], _ width: Double) -> [Int] {
        let starts = breaks(units, width)
        if starts.count < 2 {
            return starts
        }
        var low = width * 0.35
        var high = width
        for _ in 0..<K.balanceSteps {
            let middle = (low + high) * 0.5
            if breaks(units, middle).count == starts.count {
                high = middle
            } else {
                low = middle
            }
        }
        return breaks(units, high)
    }

    private func spell(_ word: inout Word, _ seed: UInt32) {
        word.letters.removeAll()
        let parts = characters(trimmedRight(word.text))
        var x = 0.0
        for (index, part) in parts.enumerated() {
            var letter = Letter(text: part)
            letter.x = x
            let lean = parts.count > 1 ? Double(index) / Double(parts.count - 1) : 0
            letter.dx = (signedUnit(seed &+ UInt32(index) &* 7) * 0.7 + (lean - 0.35) * 0.9) * word.size
                * K.assembleSpreadX
            letter.dy = signedUnit(seed &+ UInt32(index) &* 13 &+ 5) * word.size * K.assembleSpreadY
            letter.w = width(part, word.size)
            x += letter.w
            word.letters.append(letter)
        }
    }

    private func centre(_ shot: inout Shot) {
        guard !shot.words.isEmpty else {
            return
        }
        var left = 1e9
        var right = -1e9
        for word in shot.words {
            left = min(left, word.x)
            right = max(right, word.x + word.fit)
        }
        let shiftX = -(left + right) * 0.5
        let shiftY = -shot.height * 0.5
        for index in shot.words.indices {
            shot.words[index].x += shiftX
            shot.words[index].base += shiftY
        }
        shot.width = right - left
    }

    private func layoutBlock(_ shot: inout Shot, _ input: [Word], _ base: Double, _ room: Double) {
        var words = input
        var size = base
        var units: [Unit] = []
        var starts: [Int] = []
        func flow() {
            measure(&words, size)
            units = unitsOf(words, phrases: true)
            if units.contains(where: { $0.fit > room }) {
                units = unitsOf(words, phrases: false)
            }
            starts = balanced(units, room)
        }
        flow()
        while starts.count > K.maxRows && size > base * K.minShrink {
            size = floor(size * K.shrink)
            flow()
        }
        if starts.count == 1 {
            let widest = units.reduce(0) { $0 + $1.width }
            let boost = min(K.shortBoost, room * K.shortFill / max(1, widest))
            if boost > 1.05 {
                size = floor(size * boost)
                flow()
            }
        }
        let rowH = (size * K.row).rounded()
        let baseline = lineBaseline(rowH, size)
        for row in starts.indices {
            let from = starts[row]
            let to = row + 1 < starts.count ? starts[row + 1] : units.count
            var span = 0.0
            for unit in from..<to {
                span = unit + 1 == to ? span + units[unit].fit : span + units[unit].width
            }
            var x = -span * 0.5
            for unit in from..<to {
                for index in units[unit].first...units[unit].last {
                    words[index].x = x
                    words[index].base = Double(row) * rowH + baseline
                    x += words[index].width
                }
            }
        }
        shot.size = size
        shot.height = Double(starts.count) * rowH
        shot.words = words
        centre(&shot)
    }

    private func layoutCascade(_ shot: inout Shot, _ input: [Word], _ base: Double, _ room: Double) {
        var words = input
        var size = floor(base * K.cascadeBoost)
        measure(&words, size)
        var units = unitsOf(words, phrases: false)
        let widest = units.map(\.fit).max() ?? 0
        if widest > room * K.cascadeUnit {
            size = floor(size * room * K.cascadeUnit / widest)
            measure(&words, size)
            units = unitsOf(words, phrases: false)
        }
        let two: [Double] = [-0.55, 0.55]
        let three: [Double] = [-1.0, 0.85, 0.1]
        let four: [Double] = [-0.9, 0.3, -0.25, 1.0]
        let table = units.count == 2 ? two : units.count == 3 ? three : four
        let rowH = (size * K.cascadeRow).rounded()
        let baseline = lineBaseline(rowH, size)
        for unit in units.indices {
            let limit = max(0, (room - units[unit].fit) * 0.5)
            let centreX = clamp(table[min(unit, table.count - 1)] * shot.side * room * K.cascadeSpan * 0.5,
                                -limit, limit)
            var x = centreX - units[unit].fit * 0.5
            for index in units[unit].first...units[unit].last {
                words[index].x = x
                words[index].base = Double(unit) * rowH + baseline
                x += words[index].width
            }
        }
        shot.size = size
        shot.height = Double(units.count) * rowH
        shot.words = words
        centre(&shot)
    }

    private func layoutSolo(_ shot: inout Shot, _ input: [Word], _ groups: [Unit], _ base: Double,
                            _ room: Double) {
        var words = input
        let big = floor(base * K.soloBoost)
        let rowH = (big * K.row).rounded()
        shot.width = 0
        for (number, group) in groups.enumerated() {
            var size = big
            func fit() -> Double {
                var x = 0.0
                var span = 0.0
                for index in group.first...group.last {
                    words[index].size = size
                    words[index].width = width(words[index].text, size)
                    words[index].fit = width(trimmedRight(words[index].text), size)
                    span = x + words[index].fit
                    x += words[index].width
                }
                return span
            }
            var span = fit()
            if span > room * K.soloFill {
                size = floor(size * room * K.soloFill / span)
                span = fit()
            }
            let baseline = lineBaseline(rowH, size) - rowH * 0.5
            var x = -span * 0.5
            for index in group.first...group.last {
                words[index].x = x
                words[index].base = baseline
                words[index].segment = number
                x += words[index].width
            }
            shot.segments.append(Segment(start: words[group.first].start, end: 0, width: span))
            shot.width = max(shot.width, span)
        }
        for index in shot.segments.indices {
            shot.segments[index].end = index + 1 < shot.segments.count ? shot.segments[index + 1].start : Int.max
        }
        shot.size = big
        shot.height = rowH
        shot.words = words
    }

    private func addNotes(_ shot: inout Shot, _ text: String, size: Double, tone: Double, room: Double,
                          start: Int) {
        let trimmed = trimmedRight(text)
        guard !trimmed.isEmpty else {
            return
        }
        let rowH = (size * K.extraRow).rounded()
        for row in wrap(trimmed, size: size, room: room) {
            let rowWidth = width(row, size, note: true)
            var note = Note(text: row)
            note.size = size
            note.tone = tone
            note.start = start
            note.x = -rowWidth * 0.5
            note.base = shot.bottom + lineBaseline(rowH, size, note: true)
            shot.width = max(shot.width, rowWidth)
            shot.bottom += rowH
            shot.below = true
            shot.notes.append(note)
        }
    }

    private func addEchoes(_ shot: inout Shot, _ line: LyricLine, room: Double, translation: Bool, extra: Double) {
        guard let last = shot.words.last else {
            return
        }
        var source = line.backgroundWords ?? []
        if source.isEmpty && !line.background.isEmpty {
            var after = line.start
            for word in shot.words {
                after = max(after, word.start + word.duration)
            }
            source.append(LyricWord(start: after, duration: K.echoMs, text: line.background))
        }
        guard !source.isEmpty else {
            return
        }
        unwrap(&source)
        let size = max(K.extraMin, (last.size * K.echoRatio).rounded())
        var echoes: [Echo] = []
        var total = 0.0
        var echoStart = source[0].start
        for word in source {
            var echo = Echo(text: trimmedRight(word.text))
            if echo.text.isEmpty {
                continue
            }
            echo.size = size
            echo.start = word.start
            echo.duration = word.duration
            echoStart = min(echoStart, echo.start)
            echo.width = width(echo.text, size)
            echo.advance = width(word.text, size)
            total += echo.advance
            echoes.append(echo)
        }
        guard let final = echoes.last else {
            return
        }
        total += final.width - final.advance
        let backgroundTranslation = translation ? trimmedRight(line.backgroundTranslation ?? "") : ""
        var left = last.x + last.fit + last.size * K.echoGap
        let beside = shot.layout != .solo && echoes[0].start >= last.start && left + total <= room * 0.5
            && backgroundTranslation.isEmpty
        if beside {
            shot.width = max(shot.width, (left + total) * 2)
            for index in echoes.indices {
                echoes[index].x = left
                echoes[index].base = last.base
                left += echoes[index].advance
            }
        } else {
            if !shot.notes.isEmpty {
                shot.bottom += (extra * K.echoSectionGap).rounded()
            }
            let rowH = (size * K.extraRow).rounded()
            let centered = !shot.notes.isEmpty || !backgroundTranslation.isEmpty
            var from = 0
            while from < echoes.count {
                var to = from
                var span = 0.0
                while to < echoes.count && (to == from || span + echoes[to].advance <= room) {
                    span += echoes[to].advance
                    to += 1
                }
                span += echoes[to - 1].width - echoes[to - 1].advance
                let only = !centered && from == 0 && to == echoes.count && shot.layout != .solo
                let rowLeft = only
                    ? clamp(last.x + last.fit - span, -room * 0.5, max(-room * 0.5, room * 0.5 - span))
                    : -span * 0.5
                var x = rowLeft
                for index in from..<to {
                    echoes[index].x = x
                    echoes[index].base = shot.bottom + lineBaseline(rowH, size)
                    x += echoes[index].advance
                }
                shot.width = max(shot.width, max(abs(rowLeft), abs(rowLeft + span)) * 2)
                shot.bottom += rowH
                shot.below = true
                from = to
            }
            if !backgroundTranslation.isEmpty {
                shot.bottom += (size * K.echoNoteGap).rounded()
                let noteSize = clamp((extra * K.echoNoteRatio).rounded(), K.echoNoteMin, min(extra, size))
                addNotes(&shot, backgroundTranslation, size: noteSize, tone: K.echoNoteTone, room: room,
                         start: echoStart)
            }
        }
        shot.echoes = echoes
    }

    private func sings(_ line: LyricLine) -> Bool {
        !line.credit && !line.interlude
    }

    private func overlapping(_ index: Int) -> Bool {
        let line = lines[index]
        var other = index - 1
        while other >= 0 && other >= index - 3 {
            let before = lines[other]
            if sings(before) && Double(before.start + before.duration) > Double(line.start) + K.overlapMs {
                return true
            }
            other -= 1
        }
        other = index + 1
        while other < lines.count && other <= index + 3 {
            let after = lines[other]
            if sings(after) && Double(after.start) + K.overlapMs < Double(line.start + line.duration) {
                return true
            }
            other += 1
        }
        return false
    }

    private func duetSong() -> Bool {
        if duetRevision != revision {
            duetRevision = revision
            duet = lines.contains(where: \.duet)
        }
        return duet
    }

    private func titleKey() -> [Unicode.Scalar] {
        var name = title
        guard !name.isEmpty else {
            return []
        }
        for cut in [" (", "(", "（", " - ", " feat", " ft.", "[", "【"] {
            if let found = name.range(of: cut), found.lowerBound > name.startIndex {
                name = String(name[..<found.lowerBound])
            }
        }
        let key = plainKey(name)
        return key.count >= K.titleMin ? key : []
    }

    private func bindTitle(_ words: inout [Word]) {
        let key = titleKey()
        guard !key.isEmpty, words.count >= 2 else {
            return
        }
        var joined: [Unicode.Scalar] = []
        var starts: [Int] = []
        for word in words {
            starts.append(joined.count)
            joined += plainKey(word.text)
        }
        starts.append(joined.count)
        guard joined.count >= key.count else {
            return
        }
        func open(_ index: Int) -> Bool {
            index == 0 || index >= words.count || words[index - 1].text.last == " "
                || startsWide(words[index - 1].text) || startsWide(words[index].text)
        }
        for at in 0...(joined.count - key.count) where Array(joined[at..<(at + key.count)]) == key {
            guard let first = starts.firstIndex(of: at), let last = starts.firstIndex(of: at + key.count) else {
                continue
            }
            var to = last
            while to > first + 1 && starts[to - 1] == starts[to] {
                to -= 1
            }
            guard open(first), open(to) else {
                continue
            }
            for index in first..<min(to, words.count) {
                words[index].title = true
                words[index].glue = index + 1 < to
            }
        }
    }

    private func build(_ index: Int, _ w: Double, _ translation: Bool) -> Shot {
        var shot = Shot()
        guard index >= 0, index < lines.count else {
            return shot
        }
        let line = lines[index]
        shot.line = index
        shot.start = line.start
        shot.duration = line.duration
        shot.interlude = line.interlude
        var base = clamp((w * K.baseRatio).rounded(), K.baseMin, K.baseMax)
        shot.size = base
        if line.interlude {
            return shot
        }
        shot.voice = duetSong() ? (line.duet ? 1 : -1) : 0
        shot.shared = overlapping(index)
        if shot.shared {
            base = (base * K.sharedSize).rounded()
            shot.size = base
        }
        var words: [Word] = []
        let timed = !line.words.isEmpty
        if timed {
            for from in line.words where !from.text.isEmpty {
                words.append(Word(text: from.text, start: from.start, duration: from.duration))
            }
        } else {
            for piece in pieces(line.text) {
                words.append(Word(text: piece))
            }
        }
        var cursor = 0
        while cursor < words.count {
            let text = words[cursor].text
            let lead = text.firstIndex(where: { $0 != " " })
            if lead == text.startIndex {
                cursor += 1
                continue
            }
            if cursor > 0 && words[cursor - 1].text.last != " " {
                words[cursor - 1].text += " "
            }
            guard let lead else {
                words.remove(at: cursor)
                continue
            }
            words[cursor].text = String(text[lead...])
            cursor += 1
        }
        guard !words.isEmpty else {
            return shot
        }
        bindTitle(&words)
        let room = w * K.fill * (shot.shared && shot.voice != 0 ? K.sharedWidth : 1)
        measure(&words, base)
        let units = unitsOf(words, phrases: false)
        if !timed {
            let gap = clamp(Double(line.duration) * K.synthShare / Double(units.count), K.synthMin, K.synthMax)
            for (number, unit) in units.enumerated() {
                for index in unit.first...unit.last {
                    words[index].start = line.start + Int((gap * Double(number)).rounded())
                    words[index].duration = Int(gap.rounded())
                }
            }
        }
        var wideText = false
        var chars = 0
        for word in words {
            wideText = wideText || startsWide(word.text)
            chars += letterCount(word.text)
        }
        let seed = scramble(UInt32(truncatingIfNeeded: index) &* 2_654_435_761 &+ UInt32(truncatingIfNeeded: line.start))
        shot.side = seed & 1 != 0 ? -1 : 1
        shot.leave = routes[Int((seed >> 8) % 4)]
        shot.way = shot.leave == .tilt ? 1 : shot.side
        shot.move = Move(rawValue: Int((seed >> 12) % 4)) ?? .push
        shot.entry = enterZooms[Int((seed >> 16) % 3)]
        let groups = unitsOf(words, phrases: wideText)
        let pace = Double(words[words.count - 1].start - words[0].start) / Double(max(1, groups.count - 1))
        let soloFits = timed && groups.count >= K.soloMin && groups.count <= K.soloMax && pace >= K.soloPace
        let cascadeFits = !wideText && units.count >= 2 && units.count <= K.cascadeUnits && chars <= K.cascadeChars
        var options: [Layout] = [.block]
        let beat = units.count > 1
            ? Double(words[units[units.count - 1].first].start - words[0].start) / Double(units.count - 1)
            : Double(line.duration)
        shot.tempo = clamp(beat / K.tempoBase, K.tempoMin, 1)
        let hurried = beat < K.fastPace || line.duration < K.fastLine
        if hurried {
            shot.leave = .tilt
            shot.way = 1
            shot.entry = 1
        }
        if cascadeFits && !shot.shared && !hurried {
            options.append(.cascade)
        }
        if soloFits && !shot.shared && !hurried {
            options.append(.solo)
            options.append(.solo)
        }
        shot.layout = options[Int((seed >> 4) % UInt32(options.count))]
        var enter = Enter(rawValue: Int((seed >> 20) % 8)) ?? .rise
        if units.count > 9 || wideText || shot.shared {
            enter = calmEnters[Int((seed >> 20) % 4)]
        }
        if hurried {
            enter = quickEnters[Int((seed >> 20) % 3)]
        }
        let tail = units[units.count - 1]
        let tailIndex = tail.last
        let assemble = timed && !wideText && tail.first == tail.last && plainLetters(words[tailIndex].text)
            && letterCount(words[tailIndex].text) <= K.assembleMax && words[tailIndex].duration >= K.assembleMs
            && (seed >> 24) & 1 != 0 && !shot.shared && !hurried
        for index in words.indices {
            words[index].enter = enter
        }
        for unit in units {
            var from = words[unit.first].start
            var until = from
            var trigger = -1
            var letters = 0
            var named = false
            for index in unit.first...unit.last {
                from = min(from, words[index].start)
                until = max(until, words[index].start + words[index].duration)
                letters += letterCount(words[index].text)
                named = named || words[index].glue
                if trigger < 0 && longNote(words[index]) {
                    trigger = words[index].start
                }
            }
            if trigger < 0 && unit.last > unit.first && !named && until - from >= K.longNoteMs && letters > 0
                && letters <= K.longNoteChars {
                trigger = from
            }
            let whole = named || letters <= K.unitLetters
            for index in unit.first...unit.last {
                let hit = whole ? trigger : longNote(words[index]) ? words[index].start : -1
                words[index].joined = whole
                words[index].appear = whole ? from : words[index].start
                words[index].until = whole ? until : words[index].start + words[index].duration
                words[index].held = timed && hit >= 0
                words[index].emphasis = words[index].held && !shot.shared
                words[index].punchFrom = hit
                words[index].punchTo = words[index].until
            }
        }
        switch shot.layout {
        case .solo:
            for (number, group) in groups.enumerated() {
                let style: Enter = number + 1 == groups.count ? enter
                    : (seed >> UInt32(number + 5)) & 1 != 0 ? .cut : .fade
                for index in group.first...group.last {
                    words[index].enter = style
                }
            }
            layoutSolo(&shot, words, groups, base, room)
        case .cascade:
            layoutCascade(&shot, words, base, room)
        case .block:
            layoutBlock(&shot, words, base, room)
        }
        for index in shot.words.indices {
            spell(&shot.words[index], seed &+ 97 &+ UInt32(index) &* 31)
        }
        for unit in units {
            let head = shot.words[unit.first]
            let rear = shot.words[unit.last]
            let left = head.x
            let span = rear.x + rear.fit - head.x
            var level = head.joined
            for index in unit.first...unit.last {
                level = level && shot.words[index].base == head.base
            }
            for index in unit.first...unit.last {
                let base = shot.words[index].base
                shot.words[index].spanX = level ? left : shot.words[index].x
                shot.words[index].spanFit = level ? span : shot.words[index].fit
                let lead = level ? unit.first : index
                let back = level ? unit.last : index
                let opens = lead == 0 || shot.words[lead - 1].base != base
                let closes = back + 1 >= shot.words.count || shot.words[back + 1].base != base
                shot.words[index].anchor = shot.layout == .solo ? 0.5 : closes ? 0 : opens ? 1 : 0.5
                let style = shot.words[index].enter
                if unit.last > unit.first && (style == .track || (style == .type && shot.words[index].title)) {
                    shot.words[index].enter = .fade
                }
            }
        }
        shot.words[tailIndex].scatter = assemble && !shot.words[tailIndex].title
        shot.bottom = shot.height * 0.5 + shot.size * 0.3
        let extra = clamp((base * K.extraRatio).rounded(), K.extraMin, K.extraMax)
        if translation {
            addNotes(&shot, line.translation, size: extra, tone: K.extraTone, room: room, start: shot.start)
        }
        addEchoes(&shot, line, room: room, translation: translation, extra: extra)
        return shot
    }

    private func lineAt(_ ms: Double) -> Int {
        var found = -1
        for (index, line) in lines.enumerated() {
            if line.credit {
                continue
            }
            if Double(line.start) > ms {
                break
            }
            found = index
        }
        return found
    }

    private func targetAt(_ ms: Double) -> Int {
        let now = lineAt(ms + K.leadMs)
        let ahead = lineAt(ms + K.leadMax)
        if ahead == now {
            return now
        }
        if now >= 0 && ms < Double(lines[now].start + lines[now].duration) {
            return now
        }
        return ahead
    }

    private func holdOf(_ word: Word, _ ms: Double) -> Double {
        guard word.held else {
            return 0
        }
        let rise = smooth((ms - (Double(word.punchFrom) - 100)) / K.punchIn)
        let fall = 1 - smooth((ms - (Double(word.punchTo) - 150)) / K.punchOut)
        return rise * fall
    }

    private func punchOf(_ word: Word, _ ms: Double) -> Double {
        guard word.emphasis else {
            return 0
        }
        let push = clamp(Double(word.punchTo - word.punchFrom) * K.punchShare, K.punchPushMin, K.punchPushMax)
        let rise = smooth((ms - (Double(word.punchFrom) - 100)) / push)
        let fall = 1 - smooth((ms - (Double(word.punchTo) - 150)) / K.punchOut)
        return rise * fall
    }

    private func aimFor(_ shot: Shot, _ ms: Double, _ w: Double, _ h: Double) -> Aim {
        var aim = Aim()
        var fit = 1.0
        if shot.width > 1 {
            fit = min(fit, w * 0.94 / (shot.width * (1 + K.push)))
        }
        let tall = shot.bottom + shot.height * 0.5
        if tall > 1 {
            fit = min(fit, h * 0.84 / (tall * (1 + K.push)))
        }
        let progress = shot.duration > 0 ? clamp((ms - Double(shot.start)) / Double(shot.duration), 0, 1) : 0
        let travel = shot.move == .push ? progress : shot.move == .pull ? 1 - progress : 0.5
        let reach = clamp(Double(shot.duration) / K.calmLine, K.calmMin, 1)
        aim.zoom = fit * (1 + K.push * (0.5 + (travel - 0.5) * reach))
        let middle = shot.below ? (shot.bottom - shot.height * 0.5) * 0.5 : 0
        aim.y = middle
        if shot.layout != .solo, var active = shot.words.first, let last = shot.words.last {
            for word in shot.words where Double(word.start) <= ms {
                active = word
            }
            let share = (shot.layout == .cascade ? K.cascadeFollow : K.follow) * shot.tempo * reach
            aim.x = (active.x + active.fit * 0.5 - (last.x + last.fit * 0.5)) * share
            aim.y = middle + (active.base - last.base) * share
        }
        if shot.move == .drift {
            aim.x += shot.side * (progress - 0.5) * w * K.drift * reach / aim.zoom
        }
        let slackX = max(0, (w * 0.97 / aim.zoom - shot.width) * 0.5)
        let slackY = max(0, (h * 0.92 / aim.zoom - tall) * 0.5)
        aim.x = clamp(aim.x, -slackX, slackX)
        aim.y = clamp(aim.y, middle - slackY, middle + slackY)
        for word in shot.words {
            let punch = punchOf(word, ms)
            if punch <= aim.urgency {
                continue
            }
            let wide = max(1, word.spanFit)
            let close = max(aim.zoom, min(aim.zoom * K.punchGain, w * K.punchSafe / wide))
            aim.urgency = punch
            aim.zoom = mix(aim.zoom, close, punch)
            aim.x = mix(aim.x, word.spanX + word.spanFit * 0.5, punch * K.punchPull)
            aim.y = mix(aim.y, word.base - word.size * 0.3, punch * K.punchPull)
        }
        return aim
    }

    private func glyphs(_ text: String, _ x: Double, _ base: Double, _ size: Double, _ alpha: Double,
                        note: Bool = false) {
        guard !text.isEmpty, size >= 2, alpha > 0.002, let painter, let cache = note ? noteCache : lyricCache else {
            return
        }
        let entry = cache.entry(text)
        let alpha = min(1, alpha)
        if entry.bitmap {
            let font = Font(cache.font.withSize(size))
            let resolved = painter.resolve(Text(text).font(font).foregroundColor(.white.opacity(alpha)))
            painter.draw(resolved, at: CGPoint(x: x, y: base + cache.descent * size / LyricGlyphs.reference),
                         anchor: .bottomLeading)
            return
        }
        let scale = size / LyricGlyphs.reference
        let place = CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: x, ty: base)
        painter.fill(entry.path.applying(place), with: .color(.white.opacity(alpha)))
    }

    private func poseFor(_ word: Word, _ time: Double, _ tempo: Double) -> Pose {
        var pose = Pose()
        let em = word.size
        let t = time / max(0.1, tempo)
        switch word.enter {
        case .cut:
            pose.alpha = smooth(t / 45)
        case .fade:
            pose.alpha = smooth(t / 460)
        case .rise:
            pose.alpha = smooth(t / 200)
            pose.dy = (1 - easeOut(t / 340)) * 0.3 * em * (0.5 + 0.5 * tempo)
        case .grow:
            pose.alpha = smooth(t / 240)
            pose.scale = 0.7 + 0.3 * easeOut(t / 440)
        case .shrink:
            pose.alpha = smooth(t / 200)
            pose.scale = 1.34 - 0.34 * easeOut(t / 480)
        case .slide:
            pose.alpha = smooth(t / 220)
            pose.dx = (1 - easeOut(t / 400)) * 0.9 * em
        case .type:
            let count = Double(max(1, word.letters.count))
            let step = clamp(Double(word.duration) * 0.8 / count, 26, 90)
            pose.shown = Int(floor(t / step)) + 1
        case .track:
            pose.alpha = smooth(t / 320)
            pose.spacing = (1 - easeOut(t / 560)) * 0.34 * em
        }
        return pose
    }

    private func swellFor(_ word: Word, _ letter: Letter, _ ms: Double) -> Swell {
        var swell = Swell()
        let hold = holdOf(word, ms)
        if hold <= 0.01 {
            return swell
        }
        let length = max(200, Double(word.punchTo - word.punchFrom) - 150)
        let along = clamp((ms - Double(word.punchFrom)) / length, 0, 1)
        let crest = -K.holdEdge + (1 + 2 * K.holdEdge) * along
        let span = max(1, word.spanFit)
        let spread = max(K.holdSpread, K.holdWide * word.size / span)
        let edge = (word.x + letter.x - word.spanX) / span
        let away = (edge + letter.w * 0.5 / span - crest) / spread
        let peak = exp(-away * away)
        func grown(_ at: Double) -> Double {
            K.holdGrow * at + K.holdCrest * spread * 0.8862269 * (erf((at - crest) / spread) + erf(crest / spread))
        }
        swell.shift = hold * span * (grown(edge) - grown(word.anchor))
        swell.scale = 1 + hold * (K.holdGrow + K.holdCrest * peak)
        swell.lift = hold * (K.holdRise + K.holdLift * peak) * word.size
        swell.glow = hold * (0.6 + 0.9 * peak)
        return swell
    }

    private func letterOut(_ word: Word, _ letter: Letter, _ x: Double, _ y: Double, _ pixels: Double,
                           _ zoom: Double, _ shown: Double, _ lit: Double, _ ms: Double) {
        let swell = swellFor(word, letter, ms)
        let size = pixels * swell.scale
        let x = x + swell.shift * zoom
        let y = y - swell.lift * zoom
        if swell.glow > 0.02 {
            let spread = max(1, size * 0.022)
            let halo = lit * K.glow * swell.glow
            for (ox, oy) in [(spread, 0.0), (-spread, 0.0), (0.0, spread), (0.0, -spread)] {
                glyphs(letter.text, x + ox, y + oy, size, halo)
            }
        }
        glyphs(letter.text, x, y, size, shown)
    }

    private func drawWord(_ shot: Shot, _ word: Word, _ lens: Lens, _ ms: Double, _ input: Double,
                          _ crowd: Double) {
        guard !word.letters.isEmpty else {
            return
        }
        var alpha = input * (1 - K.punchDim * max(0, crowd - punchOf(word, ms)))
        if shot.layout == .solo {
            let segment = shot.segments[word.segment]
            if word.segment + 1 < shot.segments.count {
                alpha *= 1 - smooth((ms - (Double(segment.end) - K.revealLead - K.soloOut)) / K.soloOut)
            }
            if ms < Double(segment.start) - K.revealLead - 40 {
                return
            }
        }
        if alpha <= 0.003 {
            return
        }
        let end = Double(max(word.until, word.start + 120))
        let glow = ms >= Double(word.start) ? 1 - smooth((ms - end) / K.afterglow) : 1
        let tone = word.title ? 1 : K.sungTone + (1 - K.sungTone) * glow
        let pixels = word.size * lens.zoom
        if word.scatter {
            let span = clamp(Double(word.duration) * 0.7, 380, 900)
            let count = Double(word.letters.count)
            for (index, letter) in word.letters.enumerated() {
                let stagger = count > 1 ? span * 0.4 * Double(index) / (count - 1) : 0
                let u = ((ms - (Double(word.start) - K.assembleLead)) - stagger) / (span * 0.6)
                if u <= 0 {
                    continue
                }
                let away = 1 - easeOut(u)
                letterOut(word, letter, lens.x(word.x + letter.x + letter.dx * away),
                          lens.y(word.base + letter.dy * away), pixels, lens.zoom, alpha * tone * smooth(u * 1.8),
                          alpha, ms)
            }
            return
        }
        let t = ms - (Double(word.enter == .type ? word.start : word.appear) - K.revealLead)
        if t <= 0 {
            return
        }
        let pose = poseFor(word, t, shot.tempo)
        let shown = alpha * tone * pose.alpha
        let size = pixels * pose.scale
        let y = lens.y(word.base + pose.dy)
        let pivot = pose.scale > 1 ? word.spanX : word.spanX + word.spanFit * 0.5
        if pose.shown >= 0 || pose.spacing != 0 || holdOf(word, ms) > 0.01 {
            for (index, letter) in word.letters.enumerated() {
                if pose.shown >= 0 && index >= pose.shown {
                    break
                }
                let at = word.x + letter.x + Double(index) * pose.spacing
                letterOut(word, letter, lens.x(pivot + pose.dx + (at - pivot) * pose.scale), y, size,
                          lens.zoom * pose.scale, shown, alpha * pose.alpha, ms)
            }
            return
        }
        glyphs(trimmedRight(word.text), lens.x(pivot + pose.dx + (word.x - pivot) * pose.scale), y, size, shown)
    }

    private func drawEcho(_ echo: Echo, _ lens: Lens, _ ms: Double, _ alpha: Double, _ extras: Double) {
        let t = ms - (Double(echo.start) - K.revealLead)
        if t <= 0 {
            return
        }
        let end = Double(echo.start + max(echo.duration, 120))
        let live = 1 - smooth((ms - end - K.echoHold) / K.echoOut)
        let glow = 1 - smooth((ms - end) / K.afterglow)
        let tone = K.echoRest + (K.echoTone - K.echoRest) * glow
        let scale = 1 + K.echoPop * (1 - easeOut(t / K.echoSettle))
        let x = lens.x(echo.x + echo.width * 0.5) - echo.width * lens.zoom * scale * 0.5
        glyphs(echo.text, x, lens.y(echo.base), echo.size * lens.zoom * scale,
               alpha * tone * smooth(t / K.echoIn) * max(extras, live))
    }

    private func drawBars(_ shot: Shot, _ lens: Lens, _ ms: Double, _ alpha: Double) {
        guard let painter else {
            return
        }
        let source = [4, 2, 0, 1, 3]
        let reach = [0.5, 0.78, 1.0, 0.78, 0.5]
        let span = max(1, Double(shot.duration))
        let progress = clamp((ms - Double(shot.start)) / span, 0, 1)
        let unit = shot.size * lens.zoom
        let wide = unit * K.barWide
        let step = wide + unit * K.barGap
        let y = lens.y(0) - kick * unit * K.barHop
        for index in 0..<K.barCount {
            let lit = clamp(progress * Double(K.barCount) - Double(index), 0, 1)
            let idle = 0.5 + 0.5 * sin(clock * 2.4 - Double(index) * 0.9)
            let value = clamp(bars[source[index]] * K.barSound + kick * K.barKick + idle * K.barIdle, 0, 1)
            let tall = wide + (unit * K.barTall * reach[index] - wide) * value
            let at = lens.x(0) + (Double(index) - Double(K.barCount - 1) * 0.5) * step
            let rect = CGRect(x: at - wide * 0.5, y: y - tall * 0.5, width: wide, height: tall)
            painter.fill(Path(roundedRect: rect, cornerRadius: wide * 0.5),
                         with: .color(.white.opacity(alpha * (K.barDim + (1 - K.barDim) * lit))))
        }
    }

    private func drawShot(_ shot: Shot, _ lens: Lens, _ ms: Double, _ alpha: Double, _ extras: Double = 1) {
        if alpha <= 0.003 || shot.line < 0 {
            return
        }
        if shot.interlude {
            drawBars(shot, lens, ms, alpha)
            return
        }
        var crowd = 0.0
        for word in shot.words {
            crowd = max(crowd, punchOf(word, ms))
        }
        for word in shot.words {
            drawWord(shot, word, lens, ms, alpha, crowd)
        }
        let crowdDim = 1 - K.punchDim * crowd
        for note in shot.notes {
            let settled = smooth((ms - (Double(note.start) - K.revealLead)) / K.noteIn) * crowdDim
            if settled <= 0.003 {
                continue
            }
            glyphs(note.text, lens.x(note.x), lens.y(note.base), note.size * lens.zoom,
                   alpha * note.tone * settled * extras, note: true)
        }
        for echo in shot.echoes {
            drawEcho(echo, lens, ms, alpha * (1 - K.punchDim * crowd), extras)
        }
    }

    private func spotFor(_ shot: Shot, _ other: Shot, upper: Bool, _ w: Double, _ h: Double) -> Spot {
        var spot = Spot()
        spot.x = Double(shot.voice) * w * (shot.shared ? K.voiceFar : K.voiceNear)
        spot.w = shot.shared && shot.voice != 0 ? w * K.sharedWidth : w
        spot.h = h
        if other.line >= 0 && !other.interlude && other.voice == shot.voice {
            spot.y = upper ? -h * K.stackUp : h * K.stackDown
            spot.h = h * K.stackTall
        }
        return spot
    }

    private func steer(_ shot: inout Shot, _ spot: Spot, _ ms: Double, _ dt: Double) {
        let aim = aimFor(shot, ms, spot.w, spot.h)
        shot.cx = follow(shot.cx, aim.x, 6 + 2 * aim.urgency, dt)
        shot.cy = follow(shot.cy, aim.y, 6 + 2 * aim.urgency, dt)
        shot.zoom = follow(shot.zoom, aim.zoom, 7, dt)
        shot.px = follow(shot.px, spot.x, 7, dt)
        shot.py = follow(shot.py, spot.y, 7, dt)
        shot.age += dt
    }

    private func begin(_ shot: inout Shot, _ ms: Double, _ w: Double, _ h: Double) {
        let aim = aimFor(shot, ms, w, h)
        shot.cx = aim.x
        shot.cy = aim.y
        shot.zoom = aim.zoom * shot.entry
        shot.age = 0
        shot.gone = 0
        shot.placed = true
    }

    private func boxOf(_ shot: Shot) -> Box {
        let pad = shot.size * K.clearPad
        return Box(left: shot.px + (-shot.width * 0.5 - pad - shot.cx) * shot.zoom,
                   top: shot.py + (-shot.height * 0.5 - pad - shot.cy) * shot.zoom,
                   right: shot.px + (shot.width * 0.5 + pad - shot.cx) * shot.zoom,
                   bottom: shot.py + (max(shot.height * 0.5, shot.bottom) + pad - shot.cy) * shot.zoom)
    }

    private func turnFor() -> Double {
        if current.interlude || sungSpan <= 0 {
            return 0
        }
        let from = Double(current.start) / 1000
        let to = min(from + Double(current.duration) / 1000, BMKit.pitchReach())
        if (to - from) * 1000 < min(Double(current.duration), K.pitchLeast) {
            return 0
        }
        let before = BMKit.pitch(from: Double(sungStart) / 1000, to: Double(sungStart + sungSpan) / 1000)
        let after = BMKit.pitch(from: from, to: to)
        if before.isNaN || after.isNaN {
            return 0
        }
        let change = after - before
        return change >= K.pitchStep ? -1 : change <= -K.pitchStep ? 1 : 0
    }

    private func stepFor(_ old: Shot, _ w: Double, _ h: Double) -> Vec {
        let from = boxOf(old)
        let to = boxOf(current)
        let gap = max(old.size, current.size) * K.clearGap
        var way = old.way
        let turn = turnFor()
        let sideways = turn == 0 && old.leave == .pan
            && (from.right - from.left + to.right - to.left) * 0.5 + gap <= w * K.panRoom
        var step = Vec()
        if sideways {
            if lastStep.x * way < 0 {
                way = -way
            }
            let before = max(0, way > 0 ? from.right : -from.left)
            let after = max(0, way > 0 ? -to.left : to.right)
            step.x = way * clamp(before + after + gap, w * K.stepMin, w * K.stepMax)
        } else {
            if turn != 0 {
                heading = turn
            }
            way = heading
            let rows = old.py + (old.height * 0.5 + old.size * K.clearPad - old.cy) * old.zoom
            let before = max(0, way > 0 ? rows : -from.top)
            let after = max(0, way > 0 ? -to.top : to.bottom)
            step.y = way * clamp(before + after + gap, h * K.stepMin, h * K.stepMax)
        }
        return step
    }

    private func rebase(_ seat: Shot, _ step: Vec) {
        let zoom = max(0.05, current.zoom)
        for index in trail.indices {
            let past = trail[index]
            trail[index].at = Vec(
                x: current.cx + (seat.px - current.px - step.x + (past.at.x - seat.cx) * seat.zoom) / zoom,
                y: current.cy + (seat.py - current.py - step.y + (past.at.y - seat.cy) * seat.zoom) / zoom)
            trail[index].span *= seat.zoom / zoom
        }
    }

    private func lensFor(_ shot: Shot, _ stage: Lens) -> Lens {
        var lens = stage
        lens.ox += shot.px - rig.x
        lens.oy += shot.py - rig.y
        lens.cx = shot.cx
        lens.cy = shot.cy
        lens.zoom = shot.zoom
        return lens
    }

    private func lensPast(_ past: Shot, _ stage: Lens) -> Lens {
        var lens = stage
        lens.ox += current.px - rig.x + (past.at.x - current.cx) * current.zoom
        lens.oy += current.py - rig.y + (past.at.y - current.cy) * current.zoom
        lens.zoom = past.span * current.zoom
        return lens
    }

    private func veiled(_ base: GraphicsContext, _ rect: CGRect, band: Double, strength: Double) -> GraphicsContext {
        var layer = base
        guard strength > 0.001 else {
            return layer
        }
        let low = 1 - strength
        let stops = (0...6).map { step -> Gradient.Stop in
            let at = Double(step) / 6
            return Gradient.Stop(color: .white.opacity(mix(low, 1, smooth(at))), location: at)
        }
        let gradient = Gradient(stops: stops)
        let edges: [(CGPoint, CGPoint)] = [
            (CGPoint(x: rect.minX, y: rect.midY), CGPoint(x: rect.minX + band, y: rect.midY)),
            (CGPoint(x: rect.maxX, y: rect.midY), CGPoint(x: rect.maxX - band, y: rect.midY)),
            (CGPoint(x: rect.midX, y: rect.minY), CGPoint(x: rect.midX, y: rect.minY + band)),
            (CGPoint(x: rect.midX, y: rect.maxY), CGPoint(x: rect.midX, y: rect.maxY - band)),
        ]
        let cover = Path(rect.insetBy(dx: -K.edgeReach * 2, dy: -K.edgeReach * 2))
        for (start, end) in edges {
            layer.clipToLayer { mask in
                mask.fill(cover, with: .linearGradient(gradient, startPoint: start, endPoint: end))
            }
        }
        return layer
    }

    func draw(in context: GraphicsContext, size: CGSize, at date: Date, feed: MotionFeed) {
        let dt = clamp(lastDate.map { date.timeIntervalSince($0) } ?? 0, 0, 0.05)
        lastDate = date
        clock += dt
        let pulse = BMKit.pulse().map(\.doubleValue)
        if pulse.count >= K.bands + 3 {
            let strength = pulse[K.bands + 1]
            let beats = UInt32(truncatingIfNeeded: Int(pulse[K.bands + 2]))
            if beats != beatSeen {
                beatSeen = beats
                kick = max(kick, strength)
            }
            for index in 0..<K.bands {
                let band = pulse[1 + index]
                bars[index] = follow(bars[index], band, band > bars[index] ? K.barRise : K.barFall, dt)
            }
        }
        kick = follow(kick, 0, K.kickFall, dt)
        let w = Double(size.width)
        let h = Double(size.height)
        lines = feed.state.lines
        title = feed.title
        revision = feed.state.revision
        prepareFonts(feed.font)
        if w < 80 || h < 80 || lines.isEmpty {
            return
        }
        let ms = LyricClock.milliseconds()
        let song = feed.state.song
        let translation = feed.translation
        let target = targetAt(ms)
        let resized = abs(w - builtWidth) > 0.5 || abs(h - builtHeight) > 0.5 || translation != builtTranslation
            || fonts != builtFonts
        var stale = revision != builtRevision || resized
        var swapped = stale && !resized && builtRevision != .max && song == builtSong && current.placed
            && current.line >= 0
        let none = Shot()
        if swapped {
            stale = false
            builtRevision = revision
            var rebuilt = build(target, w, translation)
            if rebuilt.line >= 0 && rebuilt.interlude == current.interlude
                && abs(rebuilt.start - current.start) <= K.sameLineMs {
                let ratio = rebuilt.size / max(1, current.size)
                rebuilt.cx = current.cx * ratio
                rebuilt.cy = current.cy * ratio
                rebuilt.zoom = current.zoom / ratio
                rebuilt.age = current.age
                rebuilt.px = current.px
                rebuilt.py = current.py
                rebuilt.placed = true
                current = rebuilt
                swapped = false
            } else if partner.line >= 0 {
                outgoing = partner
                outgoing.gone = 0
                partner = Shot()
            }
        }
        if stale {
            let sameSong = revision == builtRevision
            var rebuilt = build(target, w, translation)
            let spot = spotFor(rebuilt, none, upper: false, w, h)
            if sameSong && current.placed && current.line == target {
                rebuilt.cx = current.cx
                rebuilt.cy = current.cy
                rebuilt.zoom = current.zoom
                rebuilt.age = current.age
                rebuilt.px = current.px
                rebuilt.py = current.py
                rebuilt.placed = true
            } else {
                begin(&rebuilt, ms, spot.w, spot.h)
                rebuilt.px = spot.x
                rebuilt.py = spot.y
            }
            current = rebuilt
            partner = Shot()
            outgoing = Shot()
            trail.removeAll()
            lastStep = Vec()
            heading = 1
            retrace = false
            sungSpan = 0
            rig = Vec()
            rigFrom = Vec()
            travel = 1
            builtRevision = revision
            builtSong = song
            builtWidth = w
            builtHeight = h
            builtTranslation = translation
            builtFonts = fonts
        } else if target != current.line || swapped {
            let next = build(target, w, translation)
            if current.line >= 0 && !current.interlude {
                sungStart = current.start
                sungSpan = current.duration
            }
            var unsung = current.voice != next.voice
            for word in current.words {
                unsung = unsung || word.start >= next.start
            }
            let singing = unsung && !swapped && current.line >= 0 && !current.interlude && current.line < target
                && max(ms, Double(next.start) - K.overlapLead) + K.overlapMs
                < Double(current.start) + Double(current.duration)
            var seat = Shot()
            seat.cx = current.cx
            seat.cy = current.cy
            seat.zoom = current.zoom
            seat.px = current.px
            seat.py = current.py
            let seated = current.line >= 0 && current.placed
            var prior = Shot()
            if singing && next.line >= 0 && !next.interlude {
                if partner.line >= 0 {
                    outgoing = partner
                    outgoing.gone = 0
                }
                partner = current
            } else {
                prior = current
                if partner.line >= 0 && partner.line > target {
                    partner = Shot()
                }
            }
            current = next
            let rush = clamp(Double(current.duration) / K.rushLine, K.rushMin, 1)
            if prior.line >= 0 {
                current.entry = 1
            }
            let spot = spotFor(current, partner, upper: false, w, h)
            begin(&current, ms, spot.w, spot.h)
            current.px = spot.x
            current.py = spot.y
            var step = Vec()
            if prior.line >= 0 && partner.line < 0 {
                step = stepFor(prior, w, h)
                retrace = step.y * lastStep.y < 0
                if outgoing.line >= 0 {
                    outgoing.px -= step.x
                    outgoing.py -= step.y
                }
                for index in trail.indices {
                    trail[index].shadeFrom = trail[index].shade
                    trail[index].shadeTo = 0
                }
                prior.at = Vec()
                prior.span = 1
                prior.shade = 1
                prior.shadeFrom = 1
                prior.shadeTo = prior.interlude || current.interlude ? 0 : K.trailTone
                trail.append(prior)
                if trail.count > K.trailMax {
                    trail.removeFirst()
                }
                rigFrom = Vec(x: rig.x - step.x, y: rig.y - step.y)
                rig = rigFrom
                travel = 0
                travelTime = K.travelTime * rush
                lastStep = step
            } else if prior.line >= 0 {
                outgoing = prior
                outgoing.gone = 0
            }
            outgoing.rush = rush
            if seated {
                rebase(seat, step)
            } else {
                trail.removeAll()
            }
        }
        if partner.line >= 0
            && (ms > Double(partner.start) + Double(partner.duration) + 150 || ms < Double(partner.start)) {
            outgoing = partner
            outgoing.gone = 0
            partner = Shot()
        }
        if current.line >= 0 {
            let beside = partner.line < 0 && outgoing.line >= 0 ? outgoing : partner
            steer(&current, spotFor(current, beside, upper: false, w, h), ms, dt)
        }
        if partner.line >= 0 {
            steer(&partner, spotFor(partner, current, upper: true, w, h), ms, dt)
        }
        if travel < 1 {
            travel = min(1, travel + dt / max(0.05, travelTime))
        }
        let along = 1 - pow(1 - travel, K.travelCurve)
        let glide = along * along * along * (along * (along * 6 - 15) + 10)
        rig = Vec(x: rigFrom.x * (1 - glide), y: rigFrom.y * (1 - glide))
        let crowded = partner.line >= 0 || outgoing.line >= 0
        for index in trail.indices {
            if crowded || (retrace && index + 1 < trail.count) {
                trail[index].shadeFrom = max(0, trail[index].shadeFrom - dt / K.fadeTime)
                trail[index].shadeTo = min(trail[index].shadeTo, trail[index].shadeFrom)
                    * (trail[index].shadeFrom > 0 ? 1 : 0)
            }
            trail[index].shade = mix(trail[index].shadeFrom, trail[index].shadeTo, glide)
        }
        if travel >= 1 {
            trail.removeAll { $0.shadeTo <= 0 }
        }
        if outgoing.line >= 0 {
            outgoing.gone += dt / (K.fadeTime * outgoing.rush)
            if outgoing.gone >= 1 {
                outgoing = Shot()
            }
        }
        var base = context
        base.clip(to: Path(CGRect(x: -K.edgeReach, y: 0, width: w + K.edgeReach * 2, height: h)))
        var stage = Lens()
        stage.ox = w * 0.5
        stage.oy = h * K.stageY
        let area = CGRect(x: 0, y: 0, width: w, height: h)
        let band = max(12, min(w, h) * K.edgeBand)
        painter = veiled(base, area, band: band, strength: 1)
        for past in trail {
            drawShot(past, lensPast(past, stage), ms, past.shade,
                     clamp((past.shade - K.trailTone) / (1 - K.trailTone), 0, 1))
        }
        painter = veiled(base, area, band: band, strength: 1 - glide)
        if outgoing.line >= 0 {
            drawShot(outgoing, lensFor(outgoing, stage), ms, 1 - smooth(outgoing.gone))
        }
        for shot in [partner, current] where shot.line >= 0 {
            drawShot(shot, lensFor(shot, stage), ms, smooth(shot.age / (K.enterTime * shot.tempo)))
        }
        painter = nil
    }
}
