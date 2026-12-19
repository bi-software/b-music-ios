import AVFoundation
import SwiftUI

struct RecognizeView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    @State private var state = Live<RecognizerState>(BMKit.recognizer)
    @State private var system = SystemListening()
    @State private var denied = false
    @AppStorage("recognizeSystem") private var fromSystem = false

    var body: some View {
        let current = state.value
        let listening = current?.phase == "listening"
        let waiting = system.waiting
        NavigationStack {
            VStack(spacing: 20) {
                Picker("来源", selection: $fromSystem) {
                    Text("系统声音").tag(true)
                    Text("麦克风").tag(false)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 320)
                .disabled(listening || waiting)
                .accessibilityIdentifier("recognize.source")
                Spacer(minLength: 0)
                Button {
                    if listening || waiting {
                        stop()
                    } else {
                        start()
                    }
                } label: {
                    ZStack {
                        Circle()
                            .fill(theme.accentSoft)
                            .frame(width: 190, height: 190)
                            .scaleEffect(listening ? 1 + CGFloat(min(1, current?.level ?? 0)) * 0.25 : 1)
                            .animation(.easeOut(duration: 0.15), value: current?.level)
                        Circle()
                            .fill(theme.accent)
                            .frame(width: 130, height: 130)
                        Icon(listening ? .audioWaveform : (fromSystem ? .monitorSpeaker : .mic), size: 54)
                            .foregroundStyle(theme.onAccent)
                    }
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(listening || waiting ? "停止" : "开始识别")
                .accessibilityIdentifier("recognize.toggle")
                let lines = status(current, waiting: waiting)
                VStack(spacing: 6) {
                    Text(lines.title)
                        .font(.headline)
                        .foregroundStyle(theme.textPrimary)
                    Text(lines.note)
                        .font(.subheadline)
                        .foregroundStyle(theme.textSecondary)
                }
                .multilineTextAlignment(.center)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("recognize.status")
                if denied && !fromSystem {
                    Button("在设置中允许使用麦克风") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                }
                if let matches = current?.matches, !matches.isEmpty {
                    List {
                        ForEach(Array(matches.enumerated()), id: \.offset) { index, match in
                            SongRow(song: match.song) {
                                app.play(matches.map(\.song), at: index)
                                dismiss()
                            }
                            .themedRow(theme)
                        }
                    }
                    .themedList(theme)
                } else {
                    Spacer()
                }
            }
            .padding(.horizontal)
            .padding(.top, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                BroadcastPickerHost(picker: system.picker)
                    .frame(width: 1, height: 1)
                    .opacity(0.01)
                    .accessibilityHidden(true)
            }
            .themedPage(theme)
            .navigationTitle("听歌识曲")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") {
                        dismiss()
                    }
                }
            }
        }
        .task {
            await state.follow(every: .milliseconds(100))
        }
        .onChange(of: listening) { was, now in
            if was && !now {
                system.end()
                restoreSession()
            }
        }
        .onDisappear {
            stop()
        }
    }

    private func status(_ state: RecognizerState?, waiting: Bool) -> (title: String, note: String) {
        let hint = fromSystem ? "识别手机上其他 App 正在播放的歌曲" : "识别周围正在播放的歌曲"
        if waiting {
            return ("等待开始直播", "在弹出的面板中点「开始直播」\nB Music 只取声音，不录屏幕")
        }
        switch state?.phase {
        case "listening":
            return ("正在识别", "已录制 \(Int(state?.seconds ?? 0)) 秒")
        case "found":
            return ("找到 \(state?.matches.count ?? 0) 首", "点一首播放")
        case "missed":
            return ("没有找到匹配的歌曲", hint)
        case "silent":
            return ("没有检测到声音",
                    system.used ? "请确认正在播放；Apple Music 等受版权保护的声音录不到" : "请确认麦克风可以正常使用")
        case "failed":
            return ("识别失败", state?.problem.isEmpty == false ? state!.problem : "请稍后重试")
        default:
            return ("听歌识曲", hint)
        }
    }

    private func start() {
        if fromSystem {
            BMKit.stopRecognizer()
            system.begin()
            return
        }
        system.end()
        AVAudioApplication.requestRecordPermission { granted in
            Task { @MainActor in
                denied = !granted
                guard granted else {
                    return
                }
                BMKit.pause()
                let session = AVAudioSession.sharedInstance()
                try? session.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .allowBluetoothHFP])
                try? session.setActive(true)
                BMKit.startRecognizer()
            }
        }
    }

    private func stop() {
        if state.value?.phase == "listening" {
            BMKit.stopRecognizer()
        }
        system.end()
        restoreSession()
    }

    private func restoreSession() {
        let session = AVAudioSession.sharedInstance()
        guard session.category != .playback else {
            return
        }
        try? session.setCategory(.playback, mode: .default, policy: .longFormAudio)
        try? session.setActive(true)
    }
}

@MainActor
@Observable
final class SystemListening {
    @ObservationIgnored let picker = BroadcastPicker()
    private(set) var used = false
    private let receiver = SystemAudioReceiver()
    @ObservationIgnored private var started = false

    var waiting: Bool { receiver.stage == .waiting && !started }

    init() {
        receiver.onSamples = { [weak self] data in
            self?.take(data)
        }
    }

    func begin() {
        used = true
        started = false
        receiver.open()
        #if DEBUG
        if TestHooks.fakeBroadcast() {
            return
        }
        #endif
        picker.show()
    }

    func end() {
        started = false
        guard receiver.stage != .idle else {
            return
        }
        receiver.finish()
    }

    private func take(_ data: Data) {
        if !started {
            started = true
            BMKit.startRecognizerFed()
        }
        BMKit.feedRecognizer(data)
    }
}

private struct BroadcastPickerHost: UIViewRepresentable {
    let picker: BroadcastPicker

    func makeUIView(context: Context) -> UIView {
        picker.host
    }

    func updateUIView(_ view: UIView, context: Context) {}
}

struct TogetherView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    @State private var state = Live<TogetherState>(BMKit.together)
    @State private var link = ""

    var body: some View {
        let current = state.value
        NavigationStack {
            List {
                if !app.signedIn {
                    SignInPrompt()
                        .listRowBackground(Color.clear)
                } else if let current {
                    Section {
                        HStack(spacing: 16) {
                            AvatarImage(url: app.account.value?.avatar ?? "", size: 56)
                            Icon(.headphones, size: 26)
                                .foregroundStyle(current.stage == "live" ? theme.accent : theme.textFaint)
                            if current.partner.id > 0 {
                                AvatarImage(url: current.partner.avatar, size: 56)
                            } else {
                                Circle()
                                    .strokeBorder(theme.textFaint, style: StrokeStyle(lineWidth: 1.5, dash: [4]))
                                    .frame(width: 56, height: 56)
                                    .overlay(Icon(.userPlus, size: 22).foregroundStyle(theme.textFaint))
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        Text(status(current))
                            .font(.subheadline)
                            .foregroundStyle(current.problem.isEmpty ? theme.textSecondary : theme.danger)
                            .frame(maxWidth: .infinity)
                    }
                    .listRowBackground(Color.clear)
                    if current.stage == "idle" {
                        Section {
                            Button {
                                BMKit.createRoom()
                            } label: {
                                Label("邀请好友一起听", lucide: .userPlus)
                            }
                            .accessibilityIdentifier("together.create")
                            .themedRow(theme)
                        }
                        Section("加入房间") {
                            TextField("粘贴一起听链接或房间号", text: $link)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .themedRow(theme)
                            Button("加入") {
                                BMKit.joinRoom(link)
                            }
                            .disabled(!BMKit.recognizesRoom(link))
                            .themedRow(theme)
                        }
                    } else {
                        if !current.link.isEmpty {
                            Section {
                                ShareLink(item: current.link) {
                                    Label("分享房间链接", lucide: .share)
                                }
                                .themedRow(theme)
                                Button {
                                    UIPasteboard.general.string = current.link
                                    app.say("已复制房间链接")
                                } label: {
                                    Label("复制链接", lucide: .copy)
                                }
                                .themedRow(theme)
                            }
                        }
                        if current.host && current.partner.id == 0 {
                            Section("邀请好友") {
                                ForEach(current.friends) { friend in
                                    HStack(spacing: 12) {
                                        AvatarImage(url: friend.user.avatar, size: 38)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(friend.user.nickname)
                                                .foregroundStyle(theme.textPrimary)
                                            if !friend.reason.isEmpty {
                                                Text(friend.reason)
                                                    .font(.caption)
                                                    .foregroundStyle(theme.textMuted)
                                            }
                                        }
                                        Spacer()
                                        Button(friend.invited ? "已邀请" : "邀请") {
                                            BMKit.invite(toRoom: friend.user.id)
                                        }
                                        .buttonStyle(.pill)
                                        .disabled(friend.invited || friend.inviting)
                                    }
                                    .themedRow(theme)
                                }
                                if current.friends.isEmpty {
                                    LoadState(loading: current.friendsLoading || !current.friendsLoaded,
                                              problem: current.friendsProblem, empty: "没有互相关注的好友")
                                        .listRowBackground(Color.clear)
                                }
                            }
                        }
                        Section {
                            Button(role: .destructive) {
                                BMKit.leaveRoom()
                            } label: {
                                Label(current.stage == "live" ? "结束一起听" : current.host ? "取消邀请" : "退出房间",
                                      lucide: .logOut)
                            }
                            .themedRow(theme)
                        }
                    }
                }
            }
            .themedList(theme)
            .navigationTitle("一起听")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") {
                        dismiss()
                    }
                }
            }
        }
        .task {
            await state.follow(every: .milliseconds(300))
        }
        .onChange(of: state.value?.stage) { _, stage in
            if stage == "waiting" || stage == "live", state.value?.host ?? false, !(state.value?.friendsLoaded ?? true) {
                BMKit.loadTogetherFriends()
            }
        }
    }

    private func status(_ state: TogetherState) -> String {
        if !state.problem.isEmpty {
            return state.problem
        }
        switch state.stage {
        case "starting": return "正在创建房间…"
        case "joining": return "正在加入房间…"
        case "waiting": return "房间已创建，等待好友加入"
        case "live": return "正在和 \(state.partner.nickname) 一起听"
        default: return "和好友同步收听同一首歌"
        }
    }
}

struct ShareSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    let target: ShareTarget
    @State private var contacts = Live<ShareContacts>(BMKit.shareContacts)
    @State private var picked: Set<Int64> = []
    @State private var note = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 12) {
                        CoverImage(url: target.cover, size: 120, corner: 6)
                            .frame(width: 48, height: 48)
                        Text(target.title)
                            .foregroundStyle(theme.textPrimary)
                            .lineLimit(2)
                        Spacer()
                        ShareLink(item: target.link) {
                            Icon(.external, size: 20)
                        }
                        .accessibilityLabel("系统分享")
                    }
                    TextField("说点什么（可选）", text: $note)
                }
                .themedRow(theme)
                Section("私信分享给") {
                    if let state = contacts.value {
                        ForEach(state.items) { contact in
                            Button {
                                if picked.contains(contact.id) {
                                    picked.remove(contact.id)
                                } else if picked.count < 10 {
                                    picked.insert(contact.id)
                                }
                            } label: {
                                HStack(spacing: 12) {
                                    AvatarImage(url: contact.avatar, size: 38)
                                    Text(contact.nickname)
                                        .foregroundStyle(theme.textPrimary)
                                    if contact.recent {
                                        Badge(text: "最近", color: theme.textMuted)
                                    }
                                    Spacer()
                                    Icon(picked.contains(contact.id) ? .checkCircle : .circle, size: 20)
                                        .foregroundStyle(picked.contains(contact.id) ? theme.accent : theme.textFaint)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .themedRow(theme)
                        }
                        if state.items.isEmpty {
                            LoadState(loading: state.loading || !state.loaded, problem: state.problem,
                                      empty: "还没有可以分享的好友")
                                .listRowBackground(Color.clear)
                        } else {
                            MoreFooter(loading: state.loading, more: state.more, problem: state.problem) {
                                BMKit.moreShareContacts()
                            }
                            .listRowBackground(Color.clear)
                        }
                    }
                }
            }
            .themedList(theme)
            .navigationTitle("分享")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(picked.isEmpty ? "发送" : "发送 (\(picked.count))") {
                        BMKit.share(target.kind, target: target.id, to: picked.map { NSNumber(value: $0) }, note: note)
                        dismiss()
                    }
                    .disabled(picked.isEmpty)
                }
            }
        }
        .task {
            BMKit.refreshShareContacts()
            await contacts.follow(every: .milliseconds(300))
        }
    }
}

struct CreatePlaylistSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var secret = false

    var body: some View {
        NavigationStack {
            Form {
                TextField("歌单名称", text: $name)
                    .accessibilityIdentifier("createPlaylist.name")
                Toggle("设为隐私歌单", isOn: $secret)
            }
            .navigationTitle("新建歌单")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("创建") {
                        BMKit.createPlaylist(name.trimmingCharacters(in: .whitespaces), secret: secret)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }
}
