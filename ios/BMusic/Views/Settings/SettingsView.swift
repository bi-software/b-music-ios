import AVKit
import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var app
    @State private var confirmingSignOut = false
    @State private var downloads = Live<DownloadsState>(BMKit.downloads)

    var body: some View {
        let settings = app.settings.value
        let qualities = app.player.value?.qualities ?? []
        Form {
            Section("账号") {
                if let account = app.account.value, account.signedIn {
                    HStack(spacing: 12) {
                        CoverImage(url: account.avatar, size: 120, corner: 20, placeholder: .user)
                            .frame(width: 40, height: 40)
                        VStack(alignment: .leading) {
                            Text(account.nickname)
                            if let label = account.membershipLabel {
                                Text(label)
                                    .font(.caption)
                                    .foregroundStyle(.orange)
                            }
                        }
                    }
                    Button("退出登录", role: .destructive) {
                        confirmingSignOut = true
                    }
                    .accessibilityIdentifier("settings.signOut")
                } else {
                    Button("登录网易云音乐账号") {
                        app.showingLogin = true
                    }
                }
            }
            AppearanceSection()
            PlayerBarSection()
            if let settings {
                Section {
                    Picker("播放音质", selection: Binding(get: { settings.quality }, set: { BMKit.setQuality($0) })) {
                        ForEach(Array(qualities.enumerated()), id: \.offset) { index, quality in
                            Text(quality.allowed ? quality.name : "\(quality.name)（需会员）")
                                .tag(index)
                                .disabled(!quality.allowed)
                        }
                    }
                    .accessibilityIdentifier("settings.quality")
                    OutputDeviceRow()
                } header: {
                    Text("音质和设备")
                }
                Section {
                    Toggle("音乐淡入淡出", isOn: Binding(get: { settings.fade }, set: { BMKit.setFade($0) }))
                    Toggle("音量平衡", isOn: Binding(get: { settings.volumeBalance },
                                                 set: { BMKit.setVolumeBalance($0) }))
                    Toggle("智能过渡", isOn: Binding(get: { settings.automix }, set: { BMKit.setAutomix($0) }))
                    Picker("上一曲默认行为", selection: Binding(get: { settings.previousRestarts },
                                                         set: { BMKit.setPreviousRestarts($0) })) {
                        Text("回到这一曲开头").tag(true)
                        Text("直接播放上一曲").tag(false)
                    }
                    Toggle("无版权歌曲使用其他音源", isOn: Binding(get: { settings.unblock },
                                                        set: { BMKit.setUnblock($0) }))
                    Picker("漫游偏好", selection: Binding(get: { settings.roamTaste }, set: { BMKit.setRoamTaste($0) })) {
                        Text("默认").tag(0)
                        Text("熟悉的歌").tag(1)
                        Text("没听过的歌").tag(2)
                    }
                } header: {
                    Text("播放")
                } footer: {
                    Text("无版权歌曲在官方没有播放链接时尝试第三方音源。智能过渡根据两首歌的节奏与氛围衔接切歌。")
                }
                LyricSettings(settings: settings)
            }
            if let state = downloads.value {
                Section {
                    Picker("下载音质", selection: Binding(get: { settings?.downloadQuality ?? -1 },
                                                     set: { BMKit.setDownloadQuality($0) })) {
                        Text("跟随播放音质").tag(-1)
                        ForEach(Array(qualities.enumerated()), id: \.offset) { index, quality in
                            Text(quality.allowed ? quality.name : "\(quality.name)（需会员）")
                                .tag(index)
                                .disabled(!quality.allowed)
                        }
                    }
                    .accessibilityIdentifier("settings.downloadQuality")
                    Picker("音乐命名格式", selection: Binding(get: { state.naming }, set: {
                        BMKit.setDownloadNaming($0)
                        downloads.refresh()
                    })) {
                        Text("歌曲名").tag(0)
                        Text("歌手 - 歌曲名").tag(1)
                        Text("歌曲名 - 歌手").tag(2)
                    }
                    Picker("文件分类", selection: Binding(get: { state.grouping }, set: {
                        BMKit.setDownloadGrouping($0)
                        downloads.refresh()
                    })) {
                        Text("关闭").tag(0)
                        Text("按歌手分").tag(1)
                        Text("按歌手和专辑分").tag(2)
                    }
                    if !state.folder.isEmpty,
                       let folder = URL(string: "shareddocuments://" + state.folder.addingPercentEncoding(
                           withAllowedCharacters: .urlPathAllowed)!) {
                        Button {
                            UIApplication.shared.open(folder)
                        } label: {
                            Label("打开下载文件夹", lucide: .folderOpen)
                        }
                    }
                } header: {
                    Text("下载")
                } footer: {
                    Text("下载的歌曲保存在“文件”App › 我的 iPhone › B Music › Music › B Music。")
                }
            }
            Section {
                @Bindable var app = app
                Toggle("隐藏社区功能", isOn: $app.hideCommunity)
                    .accessibilityIdentifier("settings.hideCommunity")
            } header: {
                Text("社区")
            } footer: {
                Text("隐藏关注动态、消息和私信分享。")
            }
            Section("关于") {
                LabeledContent("版本", value: BMKit.version())
                Link(destination: URL(string: "https://github.com/bi-software/b-music")!) {
                    Label("源代码", lucide: .link)
                }
            }
        }
        .navigationTitle("设置")
        .pageBackground()
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("确定退出登录？", isPresented: $confirmingSignOut, titleVisibility: .visible) {
            Button("退出登录", role: .destructive) {
                BMKit.signOut()
            }
        }
    }
}

private struct AppearanceSection: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme

    var body: some View {
        let store = app.theme
        Section("外观") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ThemeCard(name: "跟随系统", preview: nil, chosen: store.followsSystem) {
                        store.select(ThemeStore.system)
                    }
                    ForEach(store.files) { file in
                        ThemeCard(name: file.name, preview: Theme(file: file, accent: store.accent),
                                  chosen: store.selected == file.id) {
                            store.select(file.id)
                        }
                    }
                }
                .padding(.vertical, 6)
            }
            .listRowInsets(EdgeInsets(top: 4, leading: 12, bottom: 4, trailing: 12))
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("强调色")
                    Spacer()
                    if store.accent != ThemeStore.defaultAccent {
                        Button("恢复默认") {
                            store.resetAccent()
                        }
                        .font(.subheadline)
                    }
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(ThemeStore.swatches, id: \.self) { hex in
                            let color = RGBA(hex: hex) ?? ThemeStore.defaultAccent
                            Button {
                                store.setAccent(color)
                            } label: {
                                Circle()
                                    .fill(color.color)
                                    .frame(width: 30, height: 30)
                                    .overlay {
                                        if store.accent == color {
                                            Icon(.check, size: 16)
                                                .foregroundStyle(color.ink.color)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(hex)
                        }
                        ColorPicker("", selection: Binding(get: { store.accent.color },
                                                           set: { store.setAccent(RGBA(color: $0)) }),
                                    supportsOpacity: false)
                            .labelsHidden()
                            .accessibilityLabel("自定义颜色")
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }
}

private struct ThemeCard: View {
    @Environment(\.theme) private var current
    let name: String
    let preview: Theme?
    let chosen: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Group {
                    if let preview {
                        miniature(preview)
                    } else {
                        HStack(spacing: 0) {
                            Color(white: 0.96)
                            Color(white: 0.1)
                        }
                    }
                }
                .frame(width: 92, height: 62)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(chosen ? current.accent : current.outline, lineWidth: chosen ? 2.5 : 1))
                Text(name)
                    .font(.caption)
                    .foregroundStyle(chosen ? current.accentText : current.textSecondary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(chosen ? .isSelected : [])
        .accessibilityIdentifier("theme.\(name)")
    }

    private func miniature(_ theme: Theme) -> some View {
        HStack(spacing: 0) {
            theme.sidebar
                .frame(width: 24)
                .overlay(alignment: .top) {
                    VStack(spacing: 4) {
                        ForEach(0..<4, id: \.self) { index in
                            Capsule()
                                .fill(index == 0 ? theme.accent : theme.textFaint)
                                .frame(width: 14, height: 3)
                        }
                    }
                    .padding(.top, 8)
                }
            ZStack(alignment: .topLeading) {
                theme.panel
                VStack(alignment: .leading, spacing: 5) {
                    Capsule().fill(theme.textPrimary).frame(width: 34, height: 4)
                    RoundedRectangle(cornerRadius: 3).fill(theme.surfaceRaised).frame(width: 52, height: 18)
                    Capsule().fill(theme.accent).frame(width: 24, height: 5)
                }
                .padding(7)
            }
        }
    }
}

private struct PlayerBarSection: View {
    @Environment(AppModel.self) private var app
    @Environment(\.horizontalSizeClass) private var sizeClass

    private var tints: Bool {
        if #available(iOS 26.0, *) {
            return sizeClass == .regular
        }
        return true
    }

    var body: some View {
        @Bindable var app = app
        if tints {
            Section("播放栏") {
                if sizeClass == .regular {
                    Picker("播放栏样式", selection: $app.barDocked) {
                        Text("贴在底部").tag(true)
                        Text("悬浮卡片").tag(false)
                    }
                    .accessibilityIdentifier("settings.barStyle")
                }
                Toggle("播放栏颜色跟随封面", isOn: $app.barTint)
                    .accessibilityIdentifier("settings.barTint")
            }
        }
    }
}

private struct OutputDeviceRow: View {
    var body: some View {
        HStack {
            Text("输出设备")
            Spacer()
            Text(AudioRoute.current)
                .foregroundStyle(.secondary)
            RoutePicker()
                .frame(width: 32, height: 32)
        }
    }
}

private struct LyricSettings: View {
    @Environment(AppModel.self) private var app
    let settings: SettingsState

    var body: some View {
        @Bindable var app = app
        Section("歌词") {
            Picker("歌词优先来源", selection: Binding(get: { settings.lyricPriority },
                                                 set: { BMKit.setLyricPriority($0) })) {
                Text("AMLL-TTML 数据库").tag(0)
                Text("网易云歌词").tag(1)
            }
            Picker("歌词简繁转换", selection: Binding(get: { settings.lyricScript }, set: { BMKit.setLyricScript($0) })) {
                Text("不转换").tag(0)
                Text("简体").tag(1)
                Text("繁体").tag(2)
            }
            Picker("歌词显示模式", selection: $app.lyricMotion) {
                Text("滚动").tag(false)
                Text("动态").tag(true)
            }
            .accessibilityIdentifier("settings.lyricMode")
            Toggle("显示歌词翻译", isOn: $app.lyricTranslation)
            Toggle("还原被打码的脏话", isOn: Binding(get: { settings.fixFuck }, set: {
                BMKit.setFlag("fixFuck", on: $0)
                BMKit.reloadLyrics()
            }))
            fontPicker("滚动歌词字体", selection: $app.scrollFont)
            fontPicker("动态歌词字体", selection: $app.motionFont)
        }
    }

    private func fontPicker(_ title: String, selection: Binding<LyricFont>) -> some View {
        Picker(title, selection: Binding(get: { selection.wrappedValue }, set: {
            $0.prepare()
            selection.wrappedValue = $0
        })) {
            ForEach(LyricFont.allCases) { font in
                Text(font.title).tag(font)
            }
        }
    }
}

private struct RoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let view = AVRoutePickerView()
        view.prioritizesVideoDevices = false
        return view
    }

    func updateUIView(_ view: AVRoutePickerView, context: Context) {}
}

enum AudioRoute {
    static var current: String {
        let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
        guard let output = outputs.first else {
            return "系统默认"
        }
        return output.portType == .builtInSpeaker ? "扬声器" : output.portName
    }
}
