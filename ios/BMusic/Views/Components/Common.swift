import SwiftUI

struct AvatarImage: View {
    let url: String
    var size: CGFloat = 40

    var body: some View {
        CoverImage(url: url, size: Int(size * 3), corner: size / 2, placeholder: .user)
            .frame(width: size, height: size)
    }
}

struct Chips<Value: Hashable>: View {
    @Environment(\.theme) private var theme
    let options: [(Value, String)]
    @Binding var selection: Value
    var identifier = "chip"

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                    let chosen = option.0 == selection
                    Button {
                        withAnimation(.easeOut(duration: 0.15)) {
                            selection = option.0
                        }
                    } label: {
                        Text(option.1)
                            .font(.system(size: 14, weight: chosen ? .semibold : .regular))
                            .foregroundStyle(chosen ? theme.onAccent : theme.textSecondary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(chosen ? theme.accent : theme.surfaceRaised, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(chosen ? .isSelected : [])
                    .accessibilityIdentifier("\(identifier).\(option.1)")
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
        }
    }
}

struct Badge: View {
    let text: String
    var color: Color

    var body: some View {
        Text(text)
            .font(.system(size: 9, weight: .bold))
            .foregroundStyle(color)
            .padding(.horizontal, 3)
            .overlay(RoundedRectangle(cornerRadius: 3).stroke(color, lineWidth: 0.8))
    }
}

struct NavRow: View {
    @Environment(\.theme) private var theme
    let icon: Lucide
    let title: String
    var value = ""
    var badge = 0

    var body: some View {
        HStack(spacing: 14) {
            Icon(icon, size: 20)
                .foregroundStyle(theme.accent)
                .frame(width: 28)
            Text(title)
                .foregroundStyle(theme.textPrimary)
            Spacer()
            if badge > 0 {
                Text(badge > 99 ? "99+" : "\(badge)")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(theme.danger, in: Capsule())
            }
            if !value.isEmpty {
                Text(value)
                    .font(.subheadline)
                    .foregroundStyle(theme.textMuted)
            }
        }
        .contentShape(Rectangle())
    }
}

extension View {
    func themedList(_ theme: Theme) -> some View {
        scrollContentBackground(.hidden)
            .background(theme.panel.ignoresSafeArea())
    }

    func themedRow(_ theme: Theme) -> some View {
        listRowBackground(theme.surface)
    }

    func rootToolbar() -> some View {
        modifier(RootToolbar())
    }
}

private struct RootToolbar: ViewModifier {
    @Environment(AppModel.self) private var app
    @Environment(Router.self) private var router
    @Environment(\.horizontalSizeClass) private var sizeClass

    func body(content: Content) -> some View {
        content.toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    app.showingRecognizer = true
                } label: {
                    Icon(.mic, size: 21)
                }
                .accessibilityLabel("听歌识曲")
                .accessibilityIdentifier("toolbar.recognize")
                if !app.hideCommunity {
                    Button {
                        if app.requireSignIn() {
                            router.open(.messages)
                        }
                    } label: {
                        Icon(.mail, size: 21)
                            .overlay(alignment: .topTrailing) {
                                if (app.counts.value?.unread ?? 0) > 0 {
                                    Circle().fill(Color.red).frame(width: 8, height: 8).offset(x: 3, y: -2)
                                }
                            }
                    }
                    .accessibilityLabel("消息")
                    .accessibilityIdentifier("toolbar.messages")
                }
            }
        }
    }
}

enum Bytes {
    static func text(_ value: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: value, countStyle: .file)
    }
}

enum Moment {
    static func text(_ milliseconds: Int64) -> String {
        guard milliseconds > 0 else {
            return ""
        }
        let date = Date(timeIntervalSince1970: Double(milliseconds) / 1000)
        let seconds = Date().timeIntervalSince(date)
        if seconds < 60 {
            return "刚刚"
        }
        if seconds < 3600 {
            return "\(Int(seconds / 60)) 分钟前"
        }
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
        }
        if calendar.isDateInYesterday(date) {
            return "昨天 " + date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
        }
        if calendar.isDate(date, equalTo: Date(), toGranularity: .year) {
            return date.formatted(.dateTime.month(.twoDigits).day(.twoDigits))
        }
        return Format.date(milliseconds: milliseconds)
    }
}

extension View {
    func pageBackground() -> some View {
        modifier(PageBackground())
    }
}

private struct PageBackground: ViewModifier {
    @Environment(\.theme) private var theme

    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background(theme.panel.ignoresSafeArea())
    }
}

struct PillButtonStyle: ButtonStyle {
    @Environment(\.theme) private var theme
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .lineLimit(1)
            .foregroundStyle(theme.textSecondary)
            .padding(.horizontal, 14)
            .frame(minWidth: 40, minHeight: 38)
            .background(Capsule().fill(theme.surfaceRaised))
            .overlay(Capsule().fill(theme.textPrimary.opacity(configuration.isPressed ? 0.08 : 0)))
            .opacity(enabled ? 1 : 0.45)
            .contentShape(Capsule())
    }
}

extension ButtonStyle where Self == PillButtonStyle {
    static var pill: PillButtonStyle { PillButtonStyle() }
}
