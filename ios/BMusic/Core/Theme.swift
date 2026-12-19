import Observation
import SwiftUI

struct RGBA: Equatable {
    var r: Double
    var g: Double
    var b: Double
    var a: Double = 255

    init(r: Double, g: Double, b: Double, a: Double = 255) {
        self.r = r
        self.g = g
        self.b = b
        self.a = a
    }

    init?(hex: String) {
        var text = hex.trimmingCharacters(in: .whitespaces)
        guard text.hasPrefix("#") else {
            return nil
        }
        text.removeFirst()
        guard text.count == 6 || text.count == 8, let value = UInt64(text, radix: 16) else {
            return nil
        }
        if text.count == 8 {
            r = Double((value >> 24) & 0xFF)
            g = Double((value >> 16) & 0xFF)
            b = Double((value >> 8) & 0xFF)
            a = Double(value & 0xFF)
        } else {
            r = Double((value >> 16) & 0xFF)
            g = Double((value >> 8) & 0xFF)
            b = Double(value & 0xFF)
        }
    }

    init(color: Color) {
        let resolved = UIColor(color)
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        resolved.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        r = (min(1, max(0, Double(red))) * 255).rounded()
        g = (min(1, max(0, Double(green))) * 255).rounded()
        b = (min(1, max(0, Double(blue))) * 255).rounded()
        a = 255
    }

    var hex: String {
        String(format: "#%02X%02X%02X", Int(r.rounded()), Int(g.rounded()), Int(b.rounded()))
    }

    var color: Color {
        Color(.sRGB, red: r / 255, green: g / 255, blue: b / 255, opacity: a / 255)
    }

    private static func channel(_ value: Double) -> Double {
        min(255, max(0, value.rounded()))
    }

    func mixed(with other: RGBA, _ t: Double) -> RGBA {
        let f = min(1, max(0, t))
        return RGBA(r: (r + (other.r - r) * f).rounded(), g: (g + (other.g - g) * f).rounded(),
                    b: (b + (other.b - b) * f).rounded(), a: (a + (other.a - a) * f).rounded())
    }

    func adding(_ amount: Double) -> RGBA {
        RGBA(r: Self.channel(r + amount), g: Self.channel(g + amount), b: Self.channel(b + amount), a: a)
    }

    func scaled(_ factor: Double) -> RGBA {
        RGBA(r: Self.channel(r * factor), g: Self.channel(g * factor), b: Self.channel(b * factor), a: a)
    }

    func alpha(_ value: Double) -> RGBA {
        RGBA(r: r, g: g, b: b, a: value)
    }

    var ink: RGBA {
        func linear(_ channel: Double) -> Double {
            let value = channel / 255
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        let luminance = 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
        return luminance > 0.34 ? RGBA(r: 22, g: 24, b: 29) : RGBA(r: 255, g: 255, b: 255)
    }
}

struct ThemeFile: Decodable, Hashable, Identifiable {
    var id: String
    var name: String
    var base: String
    var colors: [String: String]
}

struct Theme {
    let id: String
    let name: String
    let light: Bool
    let tokens: [String: RGBA]
    let accentValue: RGBA
    let accentSoftValue: RGBA
    let accentTextValue: RGBA

    private func token(_ name: String, _ fallback: RGBA) -> Color {
        (tokens[name] ?? fallback).color
    }

    var scheme: ColorScheme { light ? .light : .dark }

    var shell: Color { token("shell", light ? RGBA(r: 255, g: 255, b: 255) : RGBA(r: 20, g: 20, b: 20)) }
    var sidebarValue: RGBA { tokens["sidebar"] ?? (light ? RGBA(r: 250, g: 250, b: 250) : RGBA(r: 23, g: 23, b: 23)) }
    var sidebar: Color { sidebarValue.color }
    var panel: Color { token("panel", light ? RGBA(r: 255, g: 255, b: 255) : RGBA(r: 17, g: 17, b: 17)) }
    var surface: Color { token("surface", light ? RGBA(r: 255, g: 255, b: 255) : RGBA(r: 22, g: 22, b: 22)) }
    var surfaceRaised: Color { token("surfaceRaised", light ? RGBA(r: 245, g: 245, b: 245) : RGBA(r: 33, g: 33, b: 33)) }
    var surfaceSunken: Color { token("surfaceSunken", light ? RGBA(r: 240, g: 240, b: 240) : RGBA(r: 29, g: 29, b: 29)) }
    var menu: Color { token("menu", light ? RGBA(r: 255, g: 255, b: 255) : RGBA(r: 26, g: 26, b: 26)) }
    var toolbar: Color { token("toolbar", light ? RGBA(r: 255, g: 255, b: 255, a: 220) : RGBA(r: 21, g: 21, b: 21, a: 210)) }
    var textPrimary: Color { token("textPrimary", light ? RGBA(r: 10, g: 10, b: 10) : RGBA(r: 222, g: 222, b: 222)) }
    var textSecondary: Color { token("textSecondary", light ? RGBA(r: 38, g: 38, b: 38) : RGBA(r: 200, g: 200, b: 200)) }
    var textMuted: Color { token("textMuted", light ? RGBA(r: 115, g: 115, b: 115) : RGBA(r: 140, g: 140, b: 140)) }
    var textFaint: Color { token("textFaint", light ? RGBA(r: 163, g: 163, b: 163) : RGBA(r: 102, g: 102, b: 102)) }
    var outline: Color { token("outline", light ? RGBA(r: 229, g: 229, b: 229) : RGBA(r: 40, g: 40, b: 40)) }
    var divider: Color { token("divider", light ? RGBA(r: 0, g: 0, b: 0, a: 20) : RGBA(r: 255, g: 255, b: 255, a: 12)) }
    var rowHover: Color { token("rowHover", light ? RGBA(r: 245, g: 245, b: 245) : RGBA(r: 37, g: 37, b: 37)) }
    var danger: Color { token("danger", RGBA(r: 214, g: 98, b: 98)) }
    var success: Color { token("success", RGBA(r: 92, g: 201, b: 138)) }
    var warning: Color { token("warning", RGBA(r: 232, g: 163, b: 61)) }
    var scrim: Color { token("scrim", RGBA(r: 0, g: 0, b: 0, a: 128)) }

    var accent: Color { accentValue.color }

    func overlay(_ alpha: Double) -> Color {
        let ink = tokens["overlay"] ?? (light ? RGBA(r: 0, g: 0, b: 0) : RGBA(r: 255, g: 255, b: 255))
        return ink.alpha(min(255, alpha * (light ? 1.15 : 1))).color
    }
    var accentSoft: Color { accentSoftValue.color }
    var accentText: Color { accentTextValue.color }
    var onAccent: Color { accentValue.ink.color }

    init(file: ThemeFile, accent: RGBA) {
        id = file.id
        name = file.name
        light = file.base == "light"
        var parsed: [String: RGBA] = [:]
        for (key, value) in file.colors {
            if let color = RGBA(hex: value) {
                parsed[key] = color
            }
        }
        tokens = parsed
        accentValue = accent
        switch file.id {
        case "light":
            accentSoftValue = RGBA(r: 255, g: 255, b: 255).mixed(with: accent, 0.14)
            accentTextValue = accent.scaled(0.72)
        case "iridium-light":
            accentSoftValue = RGBA(r: 255, g: 255, b: 255).mixed(with: accent, 0.18)
            accentTextValue = accent.scaled(0.72)
        case "iridium-dark":
            accentSoftValue = RGBA(r: 0, g: 0, b: 0).mixed(with: accent, 0.28)
            accentTextValue = accent.adding(45)
        case "dark":
            accentSoftValue = RGBA(r: 23, g: 23, b: 23).mixed(with: accent, 0.2)
            accentTextValue = accent.adding(30)
        default:
            accentSoftValue = RGBA(r: 30, g: 30, b: 30).mixed(with: accent, 0.2)
            accentTextValue = accent.adding(30)
        }
    }

    static let fallback = Theme(file: ThemeFile(id: "plain", name: "简约", base: "dark", colors: [:]),
                                accent: ThemeStore.defaultAccent)
}

@MainActor
@Observable
final class ThemeStore {
    static let shared = ThemeStore()

    nonisolated static let defaultAccent = RGBA(r: 0x4F, g: 0x7D, b: 0xFF)
    static let defaultTheme = "plain"
    static let system = "system"

    static let swatches: [String] = ["#4F7DFF", "#6366F1", "#8B5CF6", "#EC4899", "#EF4444", "#F97316", "#EAB308",
                                     "#22C55E", "#14B8A6", "#06B6D4", "#64748B"]

    private(set) var files: [ThemeFile] = []
    private(set) var selected: String = defaultTheme
    private(set) var accent: RGBA = defaultAccent
    var systemScheme: ColorScheme = .dark

    private init() {}

    func load() {
        files = (try? JSONDecoder().decode([ThemeFile].self, from: BMKit.themes())) ?? []
        let saved = BMKit.theme()
        selected = saved == Self.system || files.contains(where: { $0.id == saved }) ? saved : Self.defaultTheme
        accent = RGBA(hex: BMKit.accent()) ?? Self.defaultAccent
    }

    var followsSystem: Bool { selected == Self.system }

    var theme: Theme {
        var id = selected
        if id == Self.system {
            id = systemScheme == .light ? "light" : "dark"
        }
        guard let file = files.first(where: { $0.id == id }) ?? files.first else {
            return .fallback
        }
        return Theme(file: file, accent: accent)
    }

    func select(_ id: String) {
        selected = id
        BMKit.setTheme(id)
    }

    func setAccent(_ color: RGBA) {
        accent = color.alpha(255)
        BMKit.setAccent(accent.hex)
    }

    func resetAccent() {
        setAccent(Self.defaultAccent)
    }
}

extension Color {
    @MainActor static var brand: Color { ThemeStore.shared.theme.accent }
}

private struct ThemeKey: EnvironmentKey {
    static let defaultValue = Theme.fallback
}

extension EnvironmentValues {
    var theme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}

extension View {
    func themedPage(_ theme: Theme) -> some View {
        scrollContentBackground(.hidden)
            .background(theme.panel.ignoresSafeArea())
    }
}
