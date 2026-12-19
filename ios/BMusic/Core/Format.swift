import Foundation
import SwiftUI

enum Format {
    static func duration(seconds: Double) -> String {
        guard seconds.isFinite, seconds > 0 else {
            return "0:00"
        }
        let total = Int(seconds.rounded(.down))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let rest = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, rest)
        }
        return String(format: "%d:%02d", minutes, rest)
    }

    static func duration(milliseconds: Int64) -> String {
        duration(seconds: Double(milliseconds) / 1000.0)
    }

    static func count(_ value: Int64) -> String {
        if value >= 100_000_000 {
            return trimmed(Double(value) / 100_000_000) + "亿"
        }
        if value >= 10_000 {
            return trimmed(Double(value) / 10_000) + "万"
        }
        return String(value)
    }

    static func date(milliseconds: Int64) -> String {
        guard milliseconds > 0 else {
            return ""
        }
        let date = Date(timeIntervalSince1970: Double(milliseconds) / 1000)
        return date.formatted(.dateTime.year().month(.twoDigits).day(.twoDigits))
    }

    private static func trimmed(_ value: Double) -> String {
        let text = String(format: "%.1f", value)
        return text.hasSuffix(".0") ? String(text.dropLast(2)) : text
    }
}
