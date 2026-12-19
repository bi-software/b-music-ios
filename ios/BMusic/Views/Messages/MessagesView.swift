import SwiftUI

struct MessagesView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    @State private var tab = 0
    @State private var inbox = Live<InboxState>(BMKit.inbox)
    @State private var comments = Live<NoticeFeed> { BMKit.notices(0) }
    @State private var mentions = Live<NoticeFeed> { BMKit.notices(1) }
    @State private var notices = Live<NoticeFeed> { BMKit.notices(2) }

    var body: some View {
        let counts = app.counts.value
        List {
            Group {
                Chips(options: [(0, label("私信", counts?.messages)), (1, label("评论", counts?.comments)),
                                (2, label("@我", counts?.mentions)), (3, label("通知", counts?.notices))],
                      selection: $tab, identifier: "messages")
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                if !app.signedIn {
                    SignInPrompt()
                        .listRowBackground(Color.clear)
                } else if tab == 0 {
                    if let state = inbox.value {
                        ForEach(state.items) { item in
                            NavigationLink(value: Route.thread(MessagePeer(id: item.user, nickname: item.nickname,
                                                                           avatar: item.avatar))) {
                                ConversationRow(item: item)
                            }
                            .themedRow(theme)
                        }
                        if state.items.isEmpty {
                            LoadState(loading: state.loading || !state.loaded, problem: state.problem, empty: "暂无私信")
                                .listRowBackground(Color.clear)
                        } else {
                            MoreFooter(loading: state.loading, more: state.more, problem: state.problem) {
                                BMKit.moreInbox()
                            }
                            .listRowBackground(Color.clear)
                        }
                    }
                } else {
                    let feed = tab == 1 ? comments : tab == 2 ? mentions : notices
                    if let state = feed.value {
                        ForEach(state.items) { item in
                            NoticeRow(item: item)
                                .themedRow(theme)
                        }
                        if state.items.isEmpty {
                            LoadState(loading: state.loading || !state.loaded, problem: state.problem, empty: "暂无消息")
                                .listRowBackground(Color.clear)
                        } else {
                            MoreFooter(loading: state.loading, more: state.more, problem: state.problem) {
                                BMKit.moreNotices(tab - 1)
                            }
                            .listRowBackground(Color.clear)
                        }
                    }
                }
            }
            .listRowBackground(Color.clear)
        }
        .listStyle(.plain)
        .themedList(theme)
        .navigationTitle("消息")
        .refreshable {
            if tab == 0 {
                BMKit.refreshInbox()
                await inbox.wait { !$0.loading }
            } else {
                BMKit.refreshNotices(tab - 1)
            }
        }
        .onChange(of: tab) { _, value in
            if value > 0 {
                BMKit.refreshNotices(value - 1)
            }
        }
        .task {
            BMKit.setViewingMessages(0)
            BMKit.refreshInbox()
            await withTaskGroup(of: Void.self) { group in
                group.addTask { await inbox.follow(every: .milliseconds(400)) }
                group.addTask { await comments.follow(every: .milliseconds(500)) }
                group.addTask { await mentions.follow(every: .milliseconds(500)) }
                group.addTask { await notices.follow(every: .milliseconds(500)) }
            }
        }
        .onDisappear {
            BMKit.setViewingMessages(-1)
        }
    }

    private func label(_ title: String, _ count: Int?) -> String {
        guard let count, count > 0 else {
            return title
        }
        return "\(title) \(count > 99 ? "99+" : String(count))"
    }
}

private struct ConversationRow: View {
    @Environment(\.theme) private var theme
    let item: Conversation

    var body: some View {
        HStack(spacing: 12) {
            AvatarImage(url: item.avatar, size: 46)
                .overlay(alignment: .topTrailing) {
                    if item.unread > 0 {
                        Text("\(item.unread)")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5)
                            .background(theme.danger, in: Capsule())
                            .offset(x: 4, y: -2)
                    }
                }
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(item.nickname)
                        .font(.body.weight(.medium))
                        .foregroundStyle(theme.textPrimary)
                        .lineLimit(1)
                    Spacer()
                    Text(Moment.text(item.time))
                        .font(.caption)
                        .foregroundStyle(theme.textFaint)
                }
                Text(item.preview)
                    .font(.subheadline)
                    .foregroundStyle(theme.textMuted)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 4)
    }
}

private struct NoticeRow: View {
    @Environment(AppModel.self) private var app
    @Environment(Router.self) private var router
    @Environment(\.theme) private var theme
    let item: NoticeItem

    var body: some View {
        Button(action: open) {
            HStack(alignment: .top, spacing: 12) {
                AvatarImage(url: item.avatar, size: 40)
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 4) {
                        Text(item.nickname)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(theme.textPrimary)
                        Text(item.action)
                            .font(.subheadline)
                            .foregroundStyle(theme.textMuted)
                        Spacer()
                        Text(Moment.text(item.time))
                            .font(.caption)
                            .foregroundStyle(theme.textFaint)
                    }
                    .lineLimit(1)
                    if !item.text.isEmpty {
                        Text(item.text)
                            .font(.subheadline)
                            .foregroundStyle(theme.textSecondary)
                    }
                    if !item.quote.isEmpty {
                        Text(item.quote)
                            .font(.caption)
                            .foregroundStyle(theme.textMuted)
                            .lineLimit(2)
                            .padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(theme.surfaceSunken, in: RoundedRectangle(cornerRadius: 6))
                    }
                    if !item.subject.isEmpty {
                        HStack(spacing: 8) {
                            if !item.cover.isEmpty {
                                CoverImage(url: item.cover, size: 80, corner: 4)
                                    .frame(width: 28, height: 28)
                            }
                            Text(item.subject)
                                .font(.caption)
                                .foregroundStyle(theme.textMuted)
                                .lineLimit(1)
                        }
                    }
                }
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func open() {
        switch item.target {
        case "song":
            router.open(.comments(CommentTarget(kind: .song, id: item.resource, title: item.subject)))
        case "playlist": router.open(.playlist(item.resource))
        case "album": router.open(.album(item.resource))
        case "mv": app.mv = item.resource
        case "event": router.open(.comments(CommentTarget(kind: .event, id: item.resource, title: "动态评论")))
        case "radio": router.open(.podcast(item.resource))
        case "program": BMKit.playProgram(item.resource)
        case "user": router.open(.user(item.resource))
        default:
            if item.user > 0 {
                router.open(.user(item.user))
            }
        }
    }
}

struct ThreadView: View {
    @Environment(AppModel.self) private var app
    @Environment(Router.self) private var router
    @Environment(\.theme) private var theme
    let peer: MessagePeer
    @State private var thread: Live<ThreadState>
    @State private var draft = ""

    init(peer: MessagePeer) {
        self.peer = peer
        let id = peer.id
        _thread = State(initialValue: Live { BMKit.messageThread(id) })
    }

    var body: some View {
        let state = thread.value
        let messages = (state?.messages ?? []).sorted { $0.time < $1.time }
        ScrollViewReader { reader in
            ScrollView {
                LazyVStack(spacing: 12) {
                    if state?.more ?? false {
                        Button("更早的消息") {
                            BMKit.olderMessages(peer.id)
                        }
                        .font(.footnote)
                    }
                    ForEach(messages) { message in
                        Bubble(message: message, avatar: message.mine ? (app.account.value?.avatar ?? "") : peer.avatar)
                            .id(message.id)
                    }
                    if let state, messages.isEmpty {
                        LoadState(loading: state.loading || !state.loaded, problem: state.problem, empty: "还没有消息")
                    }
                }
                .padding(16)
            }
            .onChange(of: messages.last?.id) { _, last in
                if let last {
                    withAnimation {
                        reader.scrollTo(last, anchor: .bottom)
                    }
                }
            }
        }
        .themedPage(theme)
        .bottomBar {
            ChatComposer(draft: $draft, busy: state?.sending ?? false) {
                let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !text.isEmpty else {
                    return
                }
                BMKit.sendMessage(text, to: peer.id)
                draft = ""
            }
        }
        .toolbar(.hidden, for: .tabBar)
        .navigationTitle(peer.nickname)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    router.open(.user(peer.id))
                } label: {
                    Icon(.user, size: 20)
                }
                .accessibilityLabel("主页")
            }
        }
        .task {
            BMKit.openThread(peer.id, nickname: peer.nickname, avatar: peer.avatar)
            BMKit.setViewingMessages(peer.id)
            await thread.follow(every: .milliseconds(300))
        }
        .onAppear {
            app.chatting = true
        }
        .onDisappear {
            BMKit.setViewingMessages(0)
            app.chatting = false
        }
    }
}

private struct ChatComposer: View {
    @Environment(\.theme) private var theme
    @Binding var draft: String
    let busy: Bool
    let send: () -> Void

    private var empty: Bool {
        draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        Group {
            if #available(iOS 26.0, *) {
                GlassEffectContainer(spacing: 10) {
                    HStack(alignment: .bottom, spacing: 10) {
                        field
                            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 22))
                        button
                            .glassEffect(empty ? .regular.interactive() : .regular.tint(theme.accent).interactive(),
                                         in: .circle)
                    }
                }
            } else {
                HStack(alignment: .bottom, spacing: 10) {
                    field
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    button
                        .background(empty ? AnyShapeStyle(.ultraThinMaterial) : AnyShapeStyle(theme.accent),
                                    in: Circle())
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .animation(.easeOut(duration: 0.2), value: empty)
    }

    private var field: some View {
        TextField("发私信…", text: $draft, axis: .vertical)
            .lineLimit(1...5)
            .foregroundStyle(theme.textPrimary)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(minHeight: 44)
            .accessibilityIdentifier("thread.field")
    }

    private var button: some View {
        Button(action: send) {
            Icon(.send, size: 19)
                .foregroundStyle(empty ? theme.textFaint : theme.onAccent)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(empty || busy)
        .accessibilityLabel("发送")
        .accessibilityIdentifier("thread.send")
    }
}

private extension View {
    @ViewBuilder func bottomBar<Bar: View>(@ViewBuilder _ bar: () -> Bar) -> some View {
        if #available(iOS 26.0, *) {
            safeAreaBar(edge: .bottom, content: bar)
        } else {
            safeAreaInset(edge: .bottom, content: bar)
        }
    }
}

private struct Bubble: View {
    @Environment(AppModel.self) private var app
    @Environment(Router.self) private var router
    @Environment(\.theme) private var theme
    let message: ChatMessage
    let avatar: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            if message.mine {
                Spacer(minLength: 40)
            } else {
                AvatarImage(url: avatar, size: 34)
            }
            VStack(alignment: message.mine ? .trailing : .leading, spacing: 6) {
                if !message.content.text.isEmpty || invite {
                    VStack(alignment: .leading, spacing: 4) {
                        if !message.content.title.isEmpty && message.content.kind == "general" {
                            Text(message.content.title)
                                .font(.body.weight(.semibold))
                        }
                        if !message.content.text.isEmpty {
                            Text(message.content.text)
                                .font(.body)
                                .textSelection(.enabled)
                        }
                        if invite {
                            Button("加入一起听") {
                                join(message.content.text)
                            }
                            .font(.body.weight(.medium))
                            .foregroundStyle(theme.accentText)
                            .accessibilityIdentifier("message.joinTogether")
                        }
                    }
                    .foregroundStyle(message.mine ? theme.onAccent : theme.textPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(message.mine ? theme.accent : theme.surfaceRaised,
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                if opens || !message.content.name.isEmpty {
                    Button(action: open) {
                        HStack(spacing: 8) {
                            CoverImage(url: message.content.cover, size: 120, corner: 6)
                                .frame(width: 44, height: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(message.content.name.isEmpty ? message.content.title : message.content.name)
                                    .font(.subheadline)
                                    .foregroundStyle(theme.textPrimary)
                                    .lineLimit(1)
                                Text(message.content.detail)
                                    .font(.caption)
                                    .foregroundStyle(theme.textMuted)
                                    .lineLimit(1)
                            }
                        }
                        .padding(8)
                        .frame(maxWidth: 260, alignment: .leading)
                        .background(theme.surfaceSunken, in: RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                }
                if message.content.text.isEmpty && !opens && message.content.name.isEmpty && !invite {
                    Text(message.content.preview)
                        .font(.subheadline)
                        .foregroundStyle(theme.textMuted)
                }
            }
            if message.mine {
                AvatarImage(url: avatar, size: 34)
            } else {
                Spacer(minLength: 40)
            }
        }
    }

    private var invite: Bool {
        !message.mine && BMKit.recognizesRoom(message.content.text)
    }

    private var joinable: Bool {
        !message.mine && message.content.kind == "general" && BMKit.recognizesRoom(message.content.link)
    }

    private var webLink: Bool {
        let content = message.content
        return (content.kind == "general" || content.kind == "promotion") && content.web.hasPrefix("http")
            && !content.link.contains("listenTogether")
    }

    private var opens: Bool {
        let content = message.content
        return joinable || webLink || (content.resource > 0 && content.kind != "general" && content.kind != "promotion")
    }

    private func join(_ text: String) {
        guard app.requireSignIn() else {
            return
        }
        BMKit.joinRoom(text)
        app.showingTogether = true
    }

    private func open() {
        if joinable {
            join(message.content.link)
            return
        }
        if webLink, let url = URL(string: message.content.web) {
            UIApplication.shared.open(url)
            return
        }
        let id = message.content.resource
        switch message.content.kind {
        case "song":
            let content = message.content
            app.play([Song(id: id, name: content.name, artists: content.detail, artistIds: [],
                           artistNames: content.detail.isEmpty ? [] : [content.detail], translation: "", album: "",
                           albumId: 0, mvId: 0, cover: content.cover, durationMs: 0, vip: false, file: "")])
        case "playlist": router.open(.playlist(id))
        case "album": router.open(.album(id))
        case "artist": router.open(.artist(id))
        case "mv": app.mv = id
        case "user": router.open(.user(id))
        case "radio", "djradio": router.open(.podcast(id))
        case "program": BMKit.playProgram(id)
        default:
            if let url = URL(string: message.content.web.isEmpty ? message.content.link : message.content.web),
               url.scheme?.hasPrefix("http") ?? false {
                UIApplication.shared.open(url)
            }
        }
    }
}
