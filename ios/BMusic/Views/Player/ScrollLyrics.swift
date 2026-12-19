import CoreText
import SwiftUI
import UIKit

struct ScrollLyricsView: View {
    @Environment(AppModel.self) private var app
    let state: LyricsState
    var blankTap: (() -> Void)?
    var swipeBack: (() -> Void)?
    @State private var engine = ScrollEngine()
    static let textInset = CGFloat(S.padX)

    @State private var menu: ScrollEngine.Pick?
    @State private var menuAt: CGPoint = .zero
    @State private var held = false

    var body: some View {
        let translation = app.lyricTranslation
        let font = app.scrollFont
        TimelineView(.animation) { timeline in
            Canvas(rendersAsynchronously: false) { context, size in
                engine.draw(in: context, size: size, at: timeline.date, state: state, translation: translation,
                            font: font, generation: LyricFont.generation)
            }
        }
        .contentShape(Rectangle())
        .gesture(touches)
        .simultaneousGesture(holding)
        .accessibilityElement()
        .accessibilityLabel(currentLine)
        .accessibilityIdentifier("lyrics")
        .overlay {
            if let pick = menu {
                LyricMenu(pick: pick, at: menuAt, synced: state.synced) { text, done in
                    UIPasteboard.general.string = text
                    app.say(done)
                    close()
                } dismiss: {
                    close()
                }
            }
        }
        .onChange(of: menu == nil) { _, closed in
            engine.picked = closed ? nil : menu?.index
        }
        .onDisappear {
            engine.reset()
        }
    }

    private var touches: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { value in
                if !engine.touching && menu == nil {
                    engine.press(at: value.startLocation)
                    menuAt = value.startLocation
                    openIfHeld()
                }
                if engine.touching {
                    engine.move(by: value.translation.height, across: value.translation.width,
                                distance: hypot(value.translation.width, value.translation.height))
                }
            }
            .onEnded { value in
                held = false
                let dx = value.translation.width
                if let swipeBack, engine.sideways, dx > 70 {
                    _ = engine.release(fling: 0)
                    withAnimation(.easeInOut(duration: 0.25)) {
                        swipeBack()
                    }
                    return
                }
                switch engine.release(fling: value.predictedEndTranslation.height - value.translation.height) {
                case .seek(let ms):
                    UISelectionFeedbackGenerator().selectionChanged()
                    BMKit.seek(Double(ms) / 1000)
                    if app.player.value?.playing == false {
                        BMKit.resume()
                    }
                case .blank:
                    blankTap?()
                case .none:
                    break
                }
            }
    }

    private var holding: some Gesture {
        LongPressGesture(minimumDuration: 0.45, maximumDistance: S.slop)
            .onEnded { _ in
                held = true
                openIfHeld()
            }
    }

    private func openIfHeld() {
        guard held, menu == nil, let pick = engine.hold() else {
            return
        }
        held = false
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
            menu = pick
        }
    }

    private func close() {
        withAnimation(.easeOut(duration: 0.15)) {
            menu = nil
        }
    }

    private var currentLine: String {
        guard let index = state.lineIndex(at: Int(LyricClock.milliseconds())) else {
            return "歌词"
        }
        return state.lines[index].text
    }
}

struct LyricsWaiting: View {
    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let clock = timeline.date.timeIntervalSinceReferenceDate
                let radius = Double(min(40, max(22, size.width * 0.058))) * 0.2 * 0.8
                for j in 0..<3 {
                    let pulse = 0.5 + 0.5 * sin(clock * 4 - Double(j) * 0.7)
                    let r = radius * (0.8 + 0.2 * pulse)
                    let cx = 16 + radius + Double(j) * radius * 2.9
                    let cy = size.height * 0.34
                    context.fill(Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)),
                                 with: .color(.white.opacity(0.2 + 0.35 * pulse)))
                }
            }
        }
    }
}

private struct LyricMenu: View {
    let pick: ScrollEngine.Pick
    let at: CGPoint
    let synced: Bool
    let copy: (String, String) -> Void
    let dismiss: () -> Void

    private static let width: CGFloat = 232
    private static let row: CGFloat = 44
    private static let gap: CGFloat = 14

    var body: some View {
        GeometryReader { proxy in
            let entries = items
            let height = CGFloat(entries.count) * Self.row + 12
            let x = min(max(8, at.x - 28), proxy.size.width - Self.width - 8)
            let below = at.y + Self.gap + height <= proxy.size.height - 8
            let y = max(8, below ? at.y + Self.gap : at.y - Self.gap - height)
            ZStack(alignment: .topLeading) {
                Color.black.opacity(0.001)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: dismiss)
                VStack(spacing: 0) {
                    ForEach(entries, id: \.title) { entry in
                        Button {
                            copy(entry.text, entry.done)
                        } label: {
                            HStack(spacing: 10) {
                                Icon(.copy, size: 16)
                                    .foregroundStyle(.white.opacity(0.7))
                                Text(entry.title)
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.92))
                                    .lineLimit(1)
                                    .fixedSize()
                                Spacer(minLength: 4)
                                if !entry.detail.isEmpty {
                                    Text(entry.detail)
                                        .font(.system(size: 12).monospacedDigit())
                                        .foregroundStyle(.white.opacity(0.45))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.8)
                                }
                            }
                            .padding(.horizontal, 14)
                            .frame(height: Self.row)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressableStyle())
                    }
                }
                .padding(.vertical, 6)
                .frame(width: Self.width)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(.white.opacity(0.12), lineWidth: 0.5)
                }
                .shadow(color: .black.opacity(0.35), radius: 18, y: 8)
                .environment(\.colorScheme, .dark)
                .offset(x: x, y: y)
                .transition(.scale(scale: 0.92, anchor: below ? .top : .bottom).combined(with: .opacity))
                .accessibilityIdentifier("lyrics.menu")
            }
        }
    }

    private struct Entry {
        let title: String
        let detail: String
        let text: String
        let done: String
    }

    private var items: [Entry] {
        var out = [Entry(title: "复制原文", detail: "", text: pick.original, done: "原文已复制")]
        if !pick.translation.isEmpty {
            out.append(Entry(title: "复制译文", detail: "", text: pick.translation, done: "译文已复制"))
        }
        if synced {
            out.append(Entry(title: "复制时间戳", detail: pick.stamp, text: pick.stamp, done: "时间戳已复制"))
        }
        return out
    }
}

private enum S {
    static let inactive = 0.34
    static let browse = 0.6
    static let anchor = 0.34
    static let leadMs = 280.0
    static let stiffness = 150.0
    static let damping = 21.5
    static let step = 1.0 / 240.0
    static let idleReturn = 3.0
    static let feather = 0.55
    static let lift = 0.05
    static let wave = 0.075
    static let glow = 0.2
    static let longNoteMs = 1000
    static let longNoteChars = 7
    static let blurSteps: [Double] = [1, 2.2, 3.4, 4.6]
    static let sigmaScale = 0.75
    static let dotRadius = 0.2
    static let dotSpacing = 2.9
    static let edgeFade = 0.16
    static let padX = 16.0
    static let balanceSteps = 14
    static let slop = 8.0
}

private struct Metrics {
    var size = 32.0
    var rowH = 40.0
    var gap = 24.0
    var extraSize = 18.0
    var extraRowH = 26.0
    var extraGap = 6.0
    var creditSize = 13.0
    var creditRowH = 21.0
    var creditGap = 3.0
    var dotsH = 34.0
    var padY = 10.0
    var backSize = 23.0
    var backRowH = 31.0
    var backGap = 22.0
    var backPadY = 8.0
    var noteSize = 14.0
    var noteRowH = 21.0
    var noteGap = 2.0

    init(width: Double) {
        size = min(40, max(22, width * (width < 600 ? 0.07 : 0.058)))
        rowH = size * 1.3
        gap = size * 0.8
        extraSize = size * 0.56
        extraRowH = extraSize * 1.5
        extraGap = size * 0.18
        creditSize = extraSize
        creditRowH = extraRowH
        creditGap = extraGap * 0.5
        dotsH = size * 1.1
        padY = size * 0.34
        backSize = size * 0.72
        backRowH = backSize * 1.34
        backGap = size * 0.68
        backPadY = size * 0.24
        noteSize = max(11, extraSize * 0.8)
        noteRowH = noteSize * 1.5
        noteGap = size * 0.06
    }
}

private struct Token {
    var text: String
    var x = 0.0
    var width = 0.0
    var fit = 0.0
    var start = 0
    var duration = 0
    var emphasis = false
}

private struct Row {
    var y = 0.0
    var width = 0.0
    var text = ""
    var tokens: [Token] = []
}

private struct Item {
    var start = 0
    var duration = 0
    var interlude = false
    var credit = false
    var dynamic = false
    var right = false
    var backing = false
    var rows: [Row] = []
    var extra: [Row] = []
    var original = ""
    var translation = ""
    var height = 0.0
    var width = 0.0
    var y = 0.0
    var goal = 0.0
    var velocity = 0.0
    var shown = 0.0
    var focus = 0.0
    var blur = 0.0
    var hover = 0.0
    var dim = S.inactive
}

private struct Unit {
    var first = 0
    var last = 0
    var width = 0.0
    var fit = 0.0
}

private func clamp(_ value: Double, _ low: Double, _ high: Double) -> Double {
    min(max(value, low), high)
}

private func smooth(_ t: Double) -> Double {
    let t = clamp(t, 0, 1)
    return t * t * (3 - 2 * t)
}

private func easeOut(_ t: Double) -> Double {
    let inverse = 1 - clamp(t, 0, 1)
    return 1 - inverse * inverse * inverse
}

private func approach(_ value: Double, _ target: Double, _ speed: Double, _ dt: Double) -> Double {
    let next = target + (value - target) * exp(-speed * dt)
    return abs(next - target) < 0.0005 ? target : next
}

private func isWide(_ scalar: Unicode.Scalar) -> Bool {
    let c = scalar.value
    return (c >= 0x2E80 && c <= 0x9FFF) || (c >= 0xAC00 && c <= 0xD7AF) || (c >= 0xF900 && c <= 0xFAFF)
        || (c >= 0xFF00 && c <= 0xFFEF) || (c >= 0x20000 && c <= 0x2FA1F)
}

private func trimmedRight(_ text: String) -> String {
    var end = text.endIndex
    while end > text.startIndex, text[text.index(before: end)] == " " {
        end = text.index(before: end)
    }
    return String(text[..<end])
}

private func unwrap(_ head: inout String, _ rear: inout String, same: Bool = false) {
    let tail = trimmedRight(rear)
    let opens = head.hasPrefix("(") || head.hasPrefix("（")
    let closes = tail.hasSuffix(")") || tail.hasSuffix("）")
    guard opens, closes else {
        return
    }
    if same {
        head = String(tail.dropFirst().dropLast())
        rear = head
        return
    }
    rear = String(tail.dropLast())
    head = String(head.dropFirst())
}

private func plainTokens(_ text: String) -> [Token] {
    var out: [Token] = []
    var current = ""
    func flush() {
        if !current.isEmpty {
            out.append(Token(text: current))
            current = ""
        }
    }
    for character in text {
        let scalar = character.unicodeScalars.first!
        if character == " " {
            current.append(character)
            flush()
        } else if isWide(scalar) {
            flush()
            current = String(character)
            flush()
        } else {
            current.append(character)
        }
    }
    flush()
    return out
}

private func emphasisFor(_ word: LyricWord) -> Bool {
    guard word.duration >= S.longNoteMs else {
        return false
    }
    let core = trimmedRight(word.text)
    let count = core.count
    let letters = core.contains { character in
        let scalar = character.unicodeScalars.first!
        return isWide(scalar) || character.isLetter || character.isNumber || scalar.value >= 0x80
    }
    return letters && count > 0 && count <= S.longNoteChars
}

final class ScrollEngine {
    struct Pick: Equatable {
        let index: Int
        let original: String
        let translation: String
        let stamp: String
    }

    enum Release {
        case none
        case seek(Int)
        case blank
    }

    private var items: [Item] = []
    private var builtRevision: UInt = .max
    private var builtSong: Int64 = -1
    private var builtWidth = -1.0
    private var builtTranslation = true
    private var builtFont: LyricFont?
    private var builtGeneration = -1
    private var placed = false
    private var browsing = false
    private var browse = 0.0
    private var browseShown = 0.0
    private var idle = 0.0
    private var reveal = 0.0
    private var clock = 0.0
    private var lastDate: Date?
    private var lineShift = 0.0
    private var rowSpan = 0.0
    private var synced = false

    private var lyric: LyricGlyphs?
    private var note: LyricGlyphs?

    private(set) var touching = false
    private var pressY = 0.0
    private var dragging = false
    private(set) var sideways = false
    private var dragFrom = 0.0
    var picked: Int?
    private var hits: [(Int, Double, Double)] = []

    func reset() {
        items = []
        builtRevision = .max
        builtSong = -1
        builtWidth = -1
        placed = false
        browsing = false
        browse = 0
        browseShown = 0
        reveal = 0
        lastDate = nil
        hits = []
    }

    func press(at point: CGPoint) {
        touching = true
        dragging = false
        sideways = false
        pressY = point.y
        dragFrom = browsing ? browse : browseShown
    }

    @discardableResult
    func move(by dy: Double, across dx: Double, distance: Double) -> Bool {
        if sideways {
            return false
        }
        if !dragging && distance > S.slop && abs(dx) > abs(dy) {
            sideways = true
            return false
        }
        if !dragging && distance > S.slop {
            dragging = true
            browsing = true
            dragFrom -= dy
        }
        if dragging {
            browse = dragFrom + dy
            idle = 0
        }
        return dragging
    }

    func release(fling: Double) -> Release {
        defer {
            touching = false
            dragging = false
            sideways = false
        }
        guard touching, !sideways else {
            return .none
        }
        if dragging {
            browse += fling * 0.55
            idle = 0
            return .none
        }
        guard let index = line(at: pressY) else {
            return .blank
        }
        guard synced else {
            return .none
        }
        browsing = false
        browse = 0
        return .seek(items[index].start)
    }

    func hold() -> Pick? {
        guard touching, !dragging, !sideways, let index = line(at: pressY) else {
            return nil
        }
        let item = items[index]
        guard !item.interlude, !item.credit, !item.original.isEmpty else {
            return nil
        }
        touching = false
        picked = index
        return Pick(index: index, original: item.original, translation: item.translation,
                    stamp: Self.timestamp(item.start))
    }

    private func line(at y: Double) -> Int? {
        if let exact = hits.first(where: { y >= $0.1 && y <= $0.2 }) {
            return exact.0
        }
        let near = hits.map { ($0.0, $0.1 > y ? $0.1 - y : y - $0.2) }.min { $0.1 < $1.1 }
        guard let near, near.1 <= 28 else {
            return nil
        }
        return near.0
    }

    private static func timestamp(_ ms: Int) -> String {
        let clamped = max(0, ms)
        return String(format: "[%02d:%02d.%03d]", clamped / 60000, (clamped / 1000) % 60, clamped % 1000)
    }

    private func prepareFonts(_ font: LyricFont, _ generation: Int) {
        guard builtFont != font || builtGeneration != generation || lyric == nil else {
            return
        }
        lyric = LyricGlyphs(font: font.scrollFont(size: LyricGlyphs.reference, weight: .bold), note: false)
        note = LyricGlyphs(font: font.scrollFont(size: LyricGlyphs.reference, weight: .medium), note: true)
        builtFont = font
        builtGeneration = generation
        builtWidth = -1
    }

    private func measure(_ tokens: inout [Token], _ cache: LyricGlyphs, _ size: Double) {
        for i in tokens.indices {
            tokens[i].width = cache.width(tokens[i].text, size: size)
            tokens[i].fit = cache.width(trimmedRight(tokens[i].text), size: size)
        }
    }

    private func unitsOf(_ tokens: [Token], phrases: Bool) -> [Unit] {
        var units: [Unit] = []
        var unit = Unit()
        var open = false
        for i in tokens.indices {
            if !open {
                unit = Unit(first: i)
                open = true
            }
            unit.fit = unit.width + tokens[i].fit
            unit.width += tokens[i].width
            unit.last = i
            if !phrases || tokens[i].text.last == " " || i + 1 == tokens.count {
                units.append(unit)
                open = false
            }
        }
        return units
    }

    private func breaks(_ units: [Unit], _ width: Double) -> [Int] {
        var starts: [Int] = []
        var x = 0.0
        for i in units.indices {
            if starts.isEmpty || (x > 0 && x + units[i].fit > width) {
                starts.append(i)
                x = 0
            }
            x += units[i].width
        }
        return starts
    }

    private func flow(_ input: [Token], _ maxWidth: Double, _ rowH: Double) -> [Row] {
        guard !input.isEmpty else {
            return []
        }
        var tokens = input
        var units = unitsOf(tokens, phrases: true)
        if units.contains(where: { $0.fit > maxWidth }) {
            units = unitsOf(tokens, phrases: false)
        }
        var starts = breaks(units, maxWidth)
        if starts.count > 1 {
            let total = units.reduce(0) { $0 + $1.width }
            var low = min(maxWidth, total / Double(starts.count))
            var high = maxWidth
            for _ in 0..<S.balanceSteps {
                let middle = (low + high) * 0.5
                if breaks(units, middle).count == starts.count {
                    high = middle
                } else {
                    low = middle
                }
            }
            starts = breaks(units, high)
        }
        var rows: [Row] = []
        for r in starts.indices {
            let from = units[starts[r]].first
            let to = r + 1 < starts.count ? units[starts[r + 1]].first : tokens.count
            var row = Row(y: Double(r) * rowH)
            var x = 0.0
            for i in from..<to {
                tokens[i].x = x
                row.width = max(row.width, x + tokens[i].fit)
                row.text += tokens[i].text
                x += tokens[i].width
                row.tokens.append(tokens[i])
            }
            row.text = trimmedRight(row.text)
            rows.append(row)
        }
        return rows
    }

    private func textRows(_ text: String, _ cache: LyricGlyphs, _ size: Double, _ rowH: Double, _ top: Double,
                          _ maxWidth: Double) -> [Row] {
        var tokens = plainTokens(text)
        measure(&tokens, cache, size)
        return flow(tokens, maxWidth, rowH).map { row in
            var row = row
            row.y += top
            row.tokens = []
            return row
        }
    }

    private func backTokens(_ line: LyricLine) -> [Token] {
        guard let words = line.backgroundWords, !words.isEmpty else {
            var text = trimmedRight(line.background)
            guard !text.isEmpty else {
                return []
            }
            var rear = text
            unwrap(&text, &rear, same: true)
            return plainTokens(text)
        }
        var copy = words
        var head = copy[0].text
        var rear = copy[copy.count - 1].text
        if copy.count == 1 {
            unwrap(&head, &rear, same: true)
            copy[0].text = head
        } else {
            unwrap(&head, &rear)
            copy[0].text = head
            copy[copy.count - 1].text = rear
        }
        return copy.filter { !$0.text.isEmpty }.map { word in
            Token(text: word.text, start: word.start, duration: word.duration)
        }
    }

    private func appendItems(_ line: LyricLine, _ m: Metrics, _ maxWidth: Double, _ translation: Bool,
                             _ out: inout [Item]) {
        guard let lyric, let note else {
            return
        }
        var item = Item(start: line.start, duration: line.duration, interlude: line.interlude, credit: line.credit,
                        right: line.duet)
        if item.interlude {
            item.height = m.dotsH
            out.append(item)
            return
        }
        if item.credit {
            item.rows = textRows(line.text, note, m.creditSize, m.creditRowH, 0, maxWidth)
            item.height = Double(item.rows.count) * m.creditRowH
            item.shown = 1
            item.width = item.rows.map(\.width).max() ?? 0
            out.append(item)
            return
        }
        item.original = line.text
        item.translation = line.translation
        var tokens: [Token]
        if !line.words.isEmpty {
            item.dynamic = true
            tokens = line.words.map { word in
                Token(text: word.text, start: word.start, duration: word.duration, emphasis: emphasisFor(word))
            }
        } else {
            tokens = plainTokens(line.text)
        }
        measure(&tokens, lyric, m.size)
        item.rows = flow(tokens, maxWidth, m.rowH)
        var height = Double(item.rows.count) * m.rowH
        if translation && !line.translation.isEmpty {
            item.extra = textRows(line.translation, note, m.extraSize, m.extraRowH, height + m.extraGap, maxWidth)
            height += m.extraGap + Double(item.extra.count) * m.extraRowH
        }
        item.height = height
        item.shown = 1
        item.width = (item.rows + item.extra).map(\.width).max() ?? 0
        out.append(item)

        var echo = backTokens(line)
        guard !echo.isEmpty else {
            return
        }
        var back = Item(right: line.duet, backing: true)
        back.dynamic = !(line.backgroundWords ?? []).isEmpty
        if back.dynamic {
            let first = echo.map(\.start).min() ?? 0
            let end = echo.map { $0.start + $0.duration }.max() ?? first
            back.start = first
            back.duration = max(0, end - first)
        } else {
            back.start = line.start
            back.duration = line.duration
        }
        back.original = echo.map(\.text).joined().trimmingCharacters(in: .whitespaces)
        back.translation = line.backgroundTranslation ?? ""
        measure(&echo, note, m.backSize)
        back.rows = flow(echo, maxWidth, m.backRowH)
        var backHeight = Double(back.rows.count) * m.backRowH
        if translation, let extra = line.backgroundTranslation, !extra.isEmpty {
            back.extra = textRows(extra, note, m.noteSize, m.noteRowH, backHeight + m.noteGap, maxWidth)
            backHeight += m.noteGap + Double(back.extra.count) * m.noteRowH
        }
        back.height = backHeight
        back.shown = 1
        back.width = (back.rows + back.extra).map(\.width).max() ?? 0
        out.append(back)
    }

    private func build(_ state: LyricsState, _ width: Double, _ m: Metrics, _ translation: Bool) {
        let maxWidth = max(80, width - S.padX * 2)
        var next: [Item] = []
        next.reserveCapacity(state.lines.count)
        for line in state.lines {
            appendItems(line, m, maxWidth, translation, &next)
        }
        let same = state.revision == builtRevision && state.song == builtSong && next.count == items.count
        if same {
            for i in next.indices {
                next[i].y = items[i].y
                next[i].velocity = items[i].velocity
                next[i].shown = items[i].shown
                next[i].focus = items[i].focus
                next[i].blur = items[i].blur
                next[i].hover = items[i].hover
                next[i].dim = items[i].dim
            }
        } else {
            placed = false
            browsing = false
            browse = 0
            browseShown = 0
            reveal = 0
            picked = nil
        }
        items = next
        builtRevision = state.revision
        builtSong = state.song
        builtWidth = width
        builtTranslation = translation
    }

    private func indexAt(_ ms: Double) -> Int {
        var found = -1
        var foundStart = -1
        for i in items.indices {
            let item = items[i]
            if item.credit {
                break
            }
            if Double(item.start) > ms {
                continue
            }
            if found < 0 || item.start > foundStart || (item.start == foundStart && !item.backing)
                || (!item.backing && items[found].backing) {
                found = i
                foundStart = item.start
            }
        }
        return found
    }

    private func integrate(_ i: Int, _ target: Double, _ dt: Double) {
        var remaining = dt
        while remaining > 0 {
            let step = min(remaining, S.step)
            let force = S.stiffness * (target - items[i].y) - S.damping * items[i].velocity
            items[i].velocity += force * step
            items[i].y += items[i].velocity * step
            remaining -= step
        }
        if abs(target - items[i].y) < 0.002 && abs(items[i].velocity) < 0.02 {
            items[i].y = target
            items[i].velocity = 0
        }
    }

    private func blurFor(_ distance: Int) -> Double {
        distance <= 0 ? 0 : S.blurSteps[min(distance, S.blurSteps.count) - 1]
    }

    private func edgeFade(_ y0: Double, _ y1: Double, _ top: Double, _ bottom: Double) -> Double {
        let zone = max(1, (bottom - top) * S.edgeFade)
        let center = (y0 + y1) * 0.5
        return smooth(min((center - top) / zone, (bottom - center) / zone))
    }

    private func progressOf(_ token: Token, _ ms: Double) -> Double {
        if token.duration <= 0 {
            return ms >= Double(token.start) ? 1 : 0
        }
        return clamp((ms - Double(token.start)) / Double(token.duration), 0, 1)
    }

    private func alignOf(_ row: Row) -> Double {
        rowSpan > 0 ? max(0, rowSpan - row.width) : 0
    }

    private func baseline(_ top: Double, _ rowH: Double, _ cache: LyricGlyphs, _ size: Double) -> Double {
        let scale = size / LyricGlyphs.reference
        return top + rowH * 0.5 + (Double(cache.font.ascender) + Double(cache.font.descender)) * 0.5 * scale
    }

    private func glyphs(_ cache: LyricGlyphs, _ text: String, _ x: Double, _ base: Double, _ size: Double) -> Path {
        let scale = size / LyricGlyphs.reference
        return cache.entry(text).path.applying(CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: x, ty: base))
    }

    private func bitmap(_ context: GraphicsContext, _ cache: LyricGlyphs, _ text: String, _ x: Double,
                        _ base: Double, _ size: Double, _ alpha: Double) {
        let font = Font(cache.font.withSize(size))
        let resolved = context.resolve(Text(text).font(font).foregroundColor(.white.opacity(alpha)))
        context.draw(resolved, at: CGPoint(x: x, y: base), anchor: .bottomLeading)
    }

    private func fill(_ context: GraphicsContext, _ cache: LyricGlyphs, _ text: String, _ x: Double, _ base: Double,
                      _ size: Double, _ alpha: Double) {
        guard alpha > 0.003, !text.isEmpty else {
            return
        }
        if cache.entry(text).bitmap {
            bitmap(context, cache, text, x, base, size, alpha)
            return
        }
        context.fill(glyphs(cache, text, x, base, size), with: .color(.white.opacity(alpha)))
    }

    private func masked(_ context: GraphicsContext, _ cache: LyricGlyphs, _ text: String, _ x: Double,
                        _ base: Double, _ size: Double, edge: Double, feather: Double, lit: Double, dim: Double) {
        let entry = cache.entry(text)
        let left = edge - feather * 0.5
        let right = edge + feather * 0.5
        let width = entry.width * size / LyricGlyphs.reference
        if right <= x || abs(lit - dim) < 0.004 {
            fill(context, cache, text, x, base, size, dim)
            return
        }
        if left >= x + width {
            fill(context, cache, text, x, base, size, lit)
            return
        }
        if entry.bitmap {
            bitmap(context, cache, text, x, base, size, dim + (lit - dim) * 0.5)
            return
        }
        let stops = (0...6).map { step -> Gradient.Stop in
            let u = Double(step) / 6
            let factor = dim + (lit - dim) * smooth(1 - u)
            return Gradient.Stop(color: .white.opacity(factor), location: u)
        }
        context.fill(glyphs(cache, text, x, base, size),
                     with: .linearGradient(Gradient(stops: stops), startPoint: CGPoint(x: left, y: 0),
                                           endPoint: CGPoint(x: right, y: 0)))
    }

    private func drawEmphasis(_ context: GraphicsContext, _ token: Token, _ x: Double, _ base: Double,
                              _ p: Double, _ focus: Double, _ size: Double, edge: Double, feather: Double,
                              lit: Double, dim: Double) {
        guard let lyric else {
            return
        }
        let pieces = trimmedRight(token.text).map(String.init)
        let count = Double(pieces.count)
        let swell = sin(p * .pi) * focus
        var cursor = x
        for (i, piece) in pieces.enumerated() {
            let local = clamp(p * (count + 1) - Double(i), 0, 1)
            let rise = sin(local * .pi) * size * S.wave * focus
            let y = base - rise
            if swell > 0.01 {
                let spread = max(1, size * 0.035)
                for d in 0..<4 {
                    let ox = d == 0 ? spread : d == 1 ? -spread : 0
                    let oy = d == 2 ? spread : d == 3 ? -spread : 0
                    masked(context, lyric, piece, cursor + ox, y + oy, size, edge: edge + ox, feather: feather,
                           lit: lit * S.glow * swell, dim: 0)
                }
            }
            masked(context, lyric, piece, cursor, y, size, edge: edge, feather: feather, lit: lit, dim: dim)
            cursor += lyric.width(piece, size: size)
        }
    }

    private func drawDynamic(_ context: GraphicsContext, _ item: Item, _ left: Double, _ top: Double,
                             _ ms: Double, _ live: Bool, _ fade: Double, _ m: Metrics) {
        guard let lyric else {
            return
        }
        let lit = (item.dim + (1 - item.dim) * item.focus) * fade
        let dim = item.dim * fade
        let feather = m.size * S.feather
        for row in item.rows {
            let base = baseline(top + row.y, m.rowH, lyric, m.size)
            for token in row.tokens {
                let p = live ? progressOf(token, ms) : 1
                let x = left + alignOf(row) + token.x
                let edge = x - feather * 0.5 + p * (token.fit + feather)
                let lift = (m.size * S.lift).rounded() * easeOut(p) * item.focus
                if token.emphasis && live {
                    drawEmphasis(context, token, x, base - lift, p, item.focus, m.size, edge: edge, feather: feather,
                                 lit: lit, dim: dim)
                } else {
                    masked(context, lyric, trimmedRight(token.text), x, base - lift, m.size, edge: edge,
                           feather: feather, lit: lit, dim: dim)
                }
            }
        }
    }

    private func drawBack(_ context: GraphicsContext, _ item: Item, _ left: Double, _ top: Double, _ ms: Double,
                          _ live: Bool, _ fade: Double, _ m: Metrics) {
        guard let note else {
            return
        }
        let rest = item.dim * 0.92
        let feather = m.backSize * S.feather
        for row in item.rows {
            let base = baseline(top + row.y, m.backRowH, note, m.backSize)
            for token in row.tokens {
                let p = live ? progressOf(token, ms) : 1
                let x = left + alignOf(row) + token.x
                masked(context, note, trimmedRight(token.text), x, base, m.backSize,
                       edge: x - feather * 0.5 + p * (token.fit + feather), feather: feather,
                       lit: (rest + (0.86 - rest) * item.focus) * fade, dim: rest * fade)
            }
        }
    }

    private func drawRows(_ context: GraphicsContext, _ rows: [Row], _ left: Double, _ top: Double, _ rowH: Double,
                          _ cache: LyricGlyphs, _ size: Double, _ alpha: Double) {
        guard alpha > 0.003 else {
            return
        }
        for row in rows {
            let base = baseline(top + row.y, rowH, cache, size)
            if row.tokens.isEmpty {
                fill(context, cache, row.text, left + alignOf(row), base, size, alpha)
            } else {
                for token in row.tokens {
                    fill(context, cache, trimmedRight(token.text), left + alignOf(row) + token.x, base, size, alpha)
                }
            }
        }
    }

    private func drawDots(_ context: GraphicsContext, _ item: Item, _ left: Double, _ top: Double, _ ms: Double,
                          _ fade: Double, _ m: Metrics) {
        let elapsed = ms - Double(item.start)
        let remaining = Double(item.start + item.duration) - ms
        let span = max(1, Double(item.duration))
        let progress = clamp(elapsed / span, 0, 1)
        let opening = easeOut(elapsed / 320)
        let closing = clamp(remaining / 480, 0, 1)
        let pop = closing > 0.55 ? 1 + (1 - closing) / 0.45 * 0.2 : closing / 0.55 * 1.2
        let breathe = 1 + 0.07 * sin(clock * 3.4)
        let scale = max(0, opening * breathe * pop) * item.shown
        let alpha = fade * min(1, closing * 2) * item.shown
        let radius = m.size * S.dotRadius
        let cy = top + item.height * item.shown * 0.5
        for j in 0..<3 {
            let lit = clamp(progress * 3 - Double(j), 0, 1)
            let cx = left + radius + Double(j) * radius * S.dotSpacing
            let r = radius * scale
            context.fill(Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)),
                         with: .color(.white.opacity((0.28 + 0.72 * lit) * alpha)))
        }
    }

    func draw(in context: GraphicsContext, size: CGSize, at date: Date, state: LyricsState, translation: Bool,
              font: LyricFont, generation: Int) {
        let dt = clamp(lastDate.map { date.timeIntervalSince($0) } ?? 0, 0, 0.05)
        lastDate = date
        clock += dt
        let w = Double(size.width)
        let h = Double(size.height)
        guard w >= 60, h >= 60 else {
            return
        }
        let m = Metrics(width: w)
        prepareFonts(font, generation)
        if state.revision != builtRevision || state.song != builtSong || abs(w - builtWidth) > 0.5
            || translation != builtTranslation {
            build(state, w, m, translation)
        }
        guard !items.isEmpty, let lyric, let note else {
            return
        }
        synced = state.synced
        let ms = LyricClock.milliseconds()
        let highlight = synced ? indexAt(ms) : -1
        let target = synced ? indexAt(ms + S.leadMs) : -1
        reveal = approach(reveal, 1, 5, dt)

        var offsets = [Double](repeating: 0, count: items.count)
        var cursor = 0.0
        var creditsStarted = false
        for i in items.indices {
            if items[i].interlude {
                let live = synced && ms >= Double(items[i].start)
                    && ms < Double(items[i].start + items[i].duration) && i == highlight
                items[i].shown = approach(items[i].shown, live ? 1 : 0, 9, dt)
            }
            let item = items[i]
            if item.credit && !creditsStarted {
                creditsStarted = true
                cursor += m.gap * 0.8
            }
            offsets[i] = cursor
            let share = item.interlude ? item.shown : 1
            let stepGap = item.credit ? m.creditGap
                : (!item.interlude && i + 1 < items.count && items[i + 1].backing ? m.backGap : m.gap)
            cursor += (item.height + stepGap) * share
        }
        let contentHeight = cursor
        let anchor = synced ? h * S.anchor : m.padY * 2
        let origin = synced && target >= 0 ? offsets[target] : 0

        let menuOpen = picked != nil
        if browsing {
            if !menuOpen && !touching {
                idle += dt
            }
            let low = h * 0.5 - (anchor + contentHeight - origin)
            let high = h * 0.5 - anchor + origin
            browse = clamp(browse, min(low, 0), max(high, 0))
            if idle > S.idleReturn && synced {
                browsing = false
                browse = 0
            }
        }
        browseShown = dragging ? browse : approach(browseShown, browsing ? browse : 0, 16, dt)

        for i in items.indices {
            let goal = anchor + offsets[i] - origin
            items[i].goal = goal
            if !placed {
                items[i].y = goal
                items[i].velocity = 0
            } else {
                integrate(i, goal, dt)
            }
        }
        placed = true

        let left = S.padX
        let fadeIn = reveal
        let pressed = touching && !dragging
        let pressedLine = pressed ? line(at: pressY) : nil
        hits.removeAll(keepingCapacity: true)
        for i in items.indices {
            var item = items[i]
            let distance = highlight < 0 ? i + 1 : abs(i - highlight)
            let top = item.y + browseShown
            let span = item.interlude ? item.height * item.shown : item.height
            let bottom = top + span
            let visible = bottom >= -m.rowH && top <= h + m.rowH
            let fade = edgeFade(top, bottom, 0, h) * fadeIn
            let padY = item.backing ? m.backPadY : m.padY
            let hitTop = max(0, top - padY)
            let hitBottom = min(h, top + span + padY)
            let tappable = visible && !item.credit && span > 1 && hitBottom > hitTop
            if tappable {
                hits.append((i, hitTop, hitBottom))
            }
            let over = tappable && pressedLine == i
            let isPicked = menuOpen && i == picked
            item.hover = approach(item.hover, over || isPicked ? 1 : 0, 14, dt)
            let timed = synced && !item.interlude && !item.credit
            let sung = timed && ms >= Double(item.start) && ms < Double(item.start + item.duration)
            let sameStart = timed && highlight >= 0 && items[highlight].start == item.start
                && (item.duration <= 0 || ms < Double(item.start + item.duration))
            let focused = (i == highlight || sung || sameStart) && !item.credit
            item.focus = approach(item.focus, focused ? 1 : 0, 8.5, dt)
            let blurGoal = browsing || !synced || item.credit || over || isPicked || focused ? 0 : blurFor(distance)
            item.blur = approach(item.blur, blurGoal, 7, dt)
            item.dim = approach(item.dim, browsing || !synced || over || isPicked ? S.browse : S.inactive, 6, dt)
            items[i] = item
            guard visible, fade > 0.002 else {
                continue
            }
            rowSpan = item.right ? w - S.padX * 2 : 0
            let live = i == highlight || sung || sameStart
            context.drawLayer { layer in
                if item.blur > 0.05 {
                    layer.addFilter(.blur(radius: item.blur * S.sigmaScale))
                }
                if item.hover > 0.01 {
                    let radius = item.backing ? 11.0 : 14.0
                    let box = CGRect(x: S.padX * 0.25, y: top - padY, width: w - S.padX * 0.5,
                                     height: span + padY * 2)
                    layer.fill(Path(roundedRect: box, cornerRadius: radius),
                               with: .color(.white.opacity(0.08 * item.hover * fade)))
                }
                if item.interlude {
                    if item.shown > 0.01 {
                        drawDots(layer, item, left, top, ms, fade, m)
                    }
                    return
                }
                if item.credit {
                    drawRows(layer, item.rows, left, top, m.creditRowH, note, m.creditSize, 0.42 * fade)
                    return
                }
                let extraAlpha = (item.dim * 0.92 + (0.74 - item.dim * 0.92) * item.focus) * fade
                if item.backing {
                    if synced && item.dynamic && item.focus > 0.01 {
                        drawBack(layer, item, left, top, ms, live, fade, m)
                    } else {
                        drawRows(layer, item.rows, left, top, m.backRowH, note, m.backSize, extraAlpha)
                    }
                    drawRows(layer, item.extra, left, top, m.noteRowH, note, m.noteSize, extraAlpha * 0.82)
                    return
                }
                if item.dynamic && item.focus > 0.01 {
                    drawDynamic(layer, item, left, top, ms, live, fade, m)
                } else {
                    drawRows(layer, item.rows, left, top, m.rowH, lyric, m.size,
                             (item.dim + (1 - item.dim) * item.focus) * fade)
                }
                drawRows(layer, item.extra, left, top, m.extraRowH, note, m.extraSize, extraAlpha)
            }
        }
        rowSpan = 0
    }
}
