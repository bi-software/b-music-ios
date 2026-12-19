import SwiftUI

struct SongRow: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme

    let song: Song
    var index: Int? = nil
    var showCover = true
    var onPlay: () -> Void

    private var current: Bool { app.player.value?.song?.id == song.id }

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onPlay) {
                HStack(spacing: 12) {
                    leading
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 4) {
                            Text(song.name)
                                .font(.body)
                                .foregroundStyle(current ? theme.accentText : theme.textPrimary)
                                .lineLimit(1)
                            if !song.translation.isEmpty {
                                Text("(\(song.translation))")
                                    .font(.body)
                                    .foregroundStyle(theme.textMuted)
                                    .lineLimit(1)
                            }
                        }
                        HStack(spacing: 4) {
                            if song.vip {
                                Badge(text: "VIP", color: theme.warning)
                            }
                            if song.id > 0 && BMKit.downloaded(song.id) {
                                Icon(.arrowDownToLine, size: 11)
                                    .foregroundStyle(theme.success)
                                    .accessibilityLabel("已下载")
                            }
                            Text(song.subtitle)
                                .font(.caption)
                                .foregroundStyle(theme.textMuted)
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            SongMenu(song: song) {
                Icon(.ellipsis, size: 20)
                    .foregroundStyle(theme.textMuted)
                    .frame(width: 34, height: 34)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("更多操作")
        }
        .contextMenu {
            SongMenuItems(song: song)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("song.\(song.id)")
    }

    @ViewBuilder private var leading: some View {
        if showCover {
            CoverImage(url: song.cover, size: 120, corner: 6)
                .frame(width: 46, height: 46)
                .overlay {
                    if current {
                        NowPlayingBars()
                            .frame(width: 46, height: 46)
                            .background(.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 6))
                    }
                }
        } else if let index {
            Group {
                if current {
                    NowPlayingBars().foregroundStyle(theme.accent)
                } else {
                    Text("\(index + 1)")
                        .font(.callout.monospacedDigit())
                        .foregroundStyle(theme.textFaint)
                }
            }
            .frame(width: 28)
        }
    }
}

struct SongMenu<Label: View>: View {
    let song: Song
    @ViewBuilder var label: () -> Label

    var body: some View {
        Menu {
            SongMenuItems(song: song)
        } label: {
            label()
        }
    }
}

struct SongMenuItems: View {
    @Environment(AppModel.self) private var app
    @Environment(Router.self) private var router
    let song: Song

    var body: some View {
        Button {
            app.play([song])
        } label: {
            Label("播放", lucide: .play)
        }
        Button {
            app.playNext([song])
        } label: {
            Label("下一首播放", lucide: .listMusic)
        }
        if song.id > 0 {
            Button {
                router.open(.song(song))
            } label: {
                Label("歌曲详情", lucide: .info)
            }
            Button {
                router.open(.comments(CommentTarget(kind: .song, id: song.id, title: song.name)))
            } label: {
                Label("查看评论", lucide: .comments)
            }
            Divider()
            Button {
                app.toggleLike(song)
            } label: {
                if BMKit.likes(song.id) {
                    Label("取消喜欢", lucide: .heartOff)
                } else {
                    Label("喜欢", lucide: .heart)
                }
            }
            Button {
                app.addToPlaylist([song])
            } label: {
                Label("收藏到歌单", lucide: .folderPlus)
            }
            Menu {
                if !app.hideCommunity {
                    Button {
                        app.share(ShareTarget(kind: 0, id: song.id, title: song.name, cover: song.cover))
                    } label: {
                        Label("私信分享给好友", lucide: .send)
                    }
                }
                ShareLink(item: URL(string: "https://music.163.com/song?id=\(song.id)")!,
                          subject: Text(song.name), message: Text("\(song.name) - \(song.artists)")) {
                    Label("更多分享方式", lucide: .external)
                }
                Button {
                    UIPasteboard.general.string = "https://music.163.com/song?id=\(song.id)"
                    app.say("已复制链接")
                } label: {
                    Label("复制链接", lucide: .copy)
                }
            } label: {
                Label("分享", lucide: .share)
            }
            if song.file.isEmpty && !BMKit.downloaded(song.id) {
                Button {
                    app.download([song])
                } label: {
                    Label("下载", lucide: .download)
                }
            }
            Divider()
        }
        ForEach(Array(zip(song.artistIds, song.artistNames)).filter { $0.0 > 0 }.prefix(4), id: \.0) { artist in
            Button {
                router.open(.artist(artist.0))
            } label: {
                Label("歌手：\(artist.1)", lucide: .singer)
            }
        }
        if song.albumId > 0 {
            Button {
                router.open(.album(song.albumId))
            } label: {
                Label("专辑：\(song.album)", lucide: .album)
            }
        }
        if song.mvId > 0 {
            Button {
                app.mv = song.mvId
            } label: {
                Label("观看 MV", lucide: .video)
            }
        }
    }
}

struct NowPlayingBars: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let playing = app.player.value?.playing ?? false
        TimelineView(.animation(minimumInterval: 1.0 / 20.0, paused: !playing)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(0..<3, id: \.self) { bar in
                    let phase = playing ? (sin(time * 7 + Double(bar) * 1.7) + 1) / 2 : 0.3
                    Capsule()
                        .frame(width: 3, height: 4 + 10 * phase)
                }
            }
            .frame(height: 14, alignment: .bottom)
        }
        .foregroundStyle(.white)
    }
}
