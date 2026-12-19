import CoreText
import SwiftUI
import UIKit

enum LyricFont: String, CaseIterable, Identifiable {
    case standard = ""
    case pingFang = "PingFang SC"
    case songti = "Songti SC"
    case kaiti = "Kaiti SC"
    case mincho = "Hiragino Mincho ProN"
    case newYork = "New York"
    case times = "Times New Roman"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .standard: return "默认"
        case .pingFang: return "苹方"
        case .songti: return "宋体"
        case .kaiti: return "楷体"
        case .mincho: return "明朝"
        case .newYork: return "New York"
        case .times: return "Times New Roman"
        }
    }

    private var downloadable: [String] {
        switch self {
        case .songti: return ["STSongti-SC-Regular", "STSongti-SC-Bold"]
        case .kaiti: return ["STKaitiSC-Regular", "STKaitiSC-Bold"]
        default: return []
        }
    }

    func prepare() {
        let names = downloadable.filter { UIFont(name: $0, size: 12) == nil }
        guard !names.isEmpty else {
            return
        }
        let descriptors = names.map { CTFontDescriptorCreateWithAttributes([kCTFontNameAttribute: $0] as CFDictionary) }
        CTFontDescriptorMatchFontDescriptorsWithProgressHandler(descriptors as CFArray, nil) { state, _ in
            if state == .didFinish {
                Task { @MainActor in
                    LyricFont.generation += 1
                }
            }
            return true
        }
    }

    @MainActor static var generation = 0

    func scrollFont(size: CGFloat, weight: UIFont.Weight = .bold) -> UIFont {
        if self == .standard {
            return .systemFont(ofSize: size, weight: weight)
        }
        return face(size: size, bold: weight.rawValue >= UIFont.Weight.semibold.rawValue)
    }

    func motionFont(size: CGFloat) -> UIFont {
        if self == .standard {
            let latin = UIFont(name: "TimesNewRomanPSMT", size: size) ?? .systemFont(ofSize: size)
            let cascade = ["STSongti-SC-Regular", "HiraMinProN-W3"].map {
                UIFontDescriptor(fontAttributes: [.name: $0])
            }
            return UIFont(descriptor: latin.fontDescriptor.addingAttributes([.cascadeList: cascade]), size: size)
        }
        return face(size: size, bold: false)
    }

    private func face(size: CGFloat, bold: Bool) -> UIFont {
        switch self {
        case .standard, .pingFang:
            return .systemFont(ofSize: size, weight: bold ? .bold : .regular)
        case .newYork:
            let base = UIFont.systemFont(ofSize: size, weight: bold ? .bold : .regular)
            let serif = base.fontDescriptor.withDesign(.serif) ?? base.fontDescriptor
            return UIFont(descriptor: serif, size: size)
        case .songti, .kaiti:
            let names = downloadable
            let name = bold ? names[1] : names[0]
            if let font = UIFont(name: name, size: size) ?? UIFont(name: names[0], size: size) {
                return font
            }
            return .systemFont(ofSize: size, weight: bold ? .bold : .regular)
        case .mincho:
            return UIFont(name: bold ? "HiraMinProN-W6" : "HiraMinProN-W3", size: size) ?? .systemFont(ofSize: size)
        case .times:
            let latin = UIFont(name: bold ? "TimesNewRomanPS-BoldMT" : "TimesNewRomanPSMT", size: size)
                ?? .systemFont(ofSize: size)
            let cascade = [UIFontDescriptor(fontAttributes: [.name: bold ? "STSongti-SC-Bold" : "STSongti-SC-Regular"])]
            return UIFont(descriptor: latin.fontDescriptor.addingAttributes([.cascadeList: cascade]), size: size)
        }
    }
}
