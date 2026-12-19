import SwiftUI

struct FollowView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    @State private var feed = Live<EventFeed>(BMKit.events)
    @State private var composing = false

    var body: some View {
        List {
            Group {
                if !app.signedIn {
                    SignInPrompt(message: "登录后查看关注的人的动态")
                        .listRowBackground(Color.clear)
                } else if let state = feed.value {
                    ForEach(state.items) { item in
                        EventRow(item: item)
                            .themedRow(theme)
                    }
                    if state.items.isEmpty {
                        LoadState(loading: state.loading || state.more, problem: state.problem, empty: "暂无动态",
                                  retry: { BMKit.refreshEvents() })
                            .listRowBackground(Color.clear)
                    } else {
                        MoreFooter(loading: state.loading, more: state.more, problem: state.problem) {
                            BMKit.moreEvents()
                        }
                        .listRowBackground(Color.clear)
                    }
                }
            }
            .listRowBackground(Color.clear)
        }
        .listStyle(.plain)
        .themedList(theme)
        .navigationTitle("关注")
        .toolbar {
            if app.signedIn {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        composing = true
                    } label: {
                        Icon(.pencil, size: 20)
                    }
                    .accessibilityLabel("发动态")
                }
            }
        }
        .sheet(isPresented: $composing) {
            PublishSheet()
        }
        .refreshable {
            BMKit.refreshEvents()
            await feed.wait { !$0.loading }
        }
        .task {
            await feed.follow()
        }
        .accessibilityIdentifier("page.follow")
    }
}

private struct EventRow: View {
    @Environment(AppModel.self) private var app
    @Environment(Router.self) private var router
    @Environment(\.theme) private var theme
    let item: EventItem

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    router.open(.user(item.userId))
                } label: {
                    AvatarImage(url: item.avatar, size: 38)
                }
                .buttonStyle(.plain)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(item.nickname)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(theme.textPrimary)
                        Text(item.action)
                            .font(.subheadline)
                            .foregroundStyle(theme.textMuted)
                    }
                    .lineLimit(1)
                    Text([Moment.text(item.time), item.location].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.caption)
                        .foregroundStyle(theme.textFaint)
                }
            }
            if !item.message.isEmpty {
                Text(item.message)
                    .font(.body)
                    .foregroundStyle(theme.textSecondary)
            }
            if !item.forwardMessage.isEmpty {
                Text("@\(item.forwardUser)：\(item.forwardMessage)")
                    .font(.subheadline)
                    .foregroundStyle(theme.textMuted)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(theme.surfaceSunken, in: RoundedRectangle(cornerRadius: 8))
            }
            resource
            if !item.pictures.isEmpty {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: min(3, item.pictures.count)),
                          spacing: 6) {
                    ForEach(Array(item.pictures.prefix(9).enumerated()), id: \.offset) { _, picture in
                        CoverImage(url: picture.square.isEmpty ? picture.url : picture.square, size: 300, corner: 6)
                            .aspectRatio(1, contentMode: .fit)
                    }
                }
            }
            HStack(spacing: 24) {
                Button {
                    BMKit.likeEvent(item.id, on: !item.liked)
                } label: {
                    HStack(spacing: 5) {
                        Icon(.thumbsUp, size: 17)
                        Text(item.likes > 0 ? "\(item.likes)" : "赞")
                    }
                    .foregroundStyle(item.liked ? theme.accent : theme.textMuted)
                }
                Button {
                    router.open(.comments(CommentTarget(kind: .event, id: item.id, title: "动态评论")))
                } label: {
                    HStack(spacing: 5) {
                        Icon(.comments, size: 17)
                        Text(item.comments > 0 ? "\(item.comments)" : "评论")
                    }
                    .foregroundStyle(theme.textMuted)
                }
                Spacer()
            }
            .font(.caption)
            .buttonStyle(.plain)
        }
        .padding(.vertical, 6)
    }

    @ViewBuilder private var resource: some View {
        if item.song.id > 0 {
            Button {
                app.play([item.song])
            } label: {
                card(cover: item.song.cover, title: item.song.name, detail: item.song.artists, icon: .play)
            }
            .buttonStyle(.plain)
        } else if item.resourceId > 0 {
            Button {
                open()
            } label: {
                card(cover: item.resourceCover, title: item.resourceName, detail: item.resourceDetail, icon: .chevronRight)
            }
            .buttonStyle(.plain)
        }
    }

    private func open() {
        switch item.resource {
        case "playlist": router.open(.playlist(item.resourceId))
        case "album": router.open(.album(item.resourceId))
        case "artist": router.open(.artist(item.resourceId))
        case "mv": app.mv = item.resourceId
        case "radio", "djradio": router.open(.podcast(item.resourceId))
        case "program": BMKit.playProgram(item.resourceId)
        default: break
        }
    }

    private func card(cover: String, title: String, detail: String, icon: Lucide) -> some View {
        HStack(spacing: 10) {
            CoverImage(url: cover, size: 120, corner: 6)
                .frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(theme.textPrimary)
                    .lineLimit(1)
                if !detail.isEmpty {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(theme.textMuted)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            Icon(icon, size: 16)
                .foregroundStyle(theme.textMuted)
        }
        .padding(8)
        .background(theme.surfaceSunken, in: RoundedRectangle(cornerRadius: 8))
        .contentShape(Rectangle())
    }
}

private struct PublishSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    @State private var text = ""
    @State private var withSong = true

    var body: some View {
        let song = app.player.value?.song
        NavigationStack {
            Form {
                Section {
                    TextField("说点什么…", text: $text, axis: .vertical)
                        .lineLimit(4...10)
                }
                .themedRow(theme)
                if let song, song.id > 0 {
                    Section {
                        Toggle(isOn: $withSong) {
                            Text("分享正在播放：\(song.name)")
                                .lineLimit(1)
                        }
                    }
                    .themedRow(theme)
                }
            }
            .themedList(theme)
            .navigationTitle("发动态")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("发布") {
                        BMKit.publishEvent(text, song: withSong ? (song?.id ?? 0) : 0)
                        dismiss()
                    }
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || text.count > 1000)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
