import AVKit
import SwiftUI

struct MvView: View {
    @Environment(AppModel.self) private var app
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    @State private var current: Int64
    @State private var state: Live<MvState>
    @State private var player = AVPlayer()
    @State private var loadedUrl = ""
    @State private var history: [Int64] = []

    init(id: Int64) {
        _current = State(initialValue: id)
        _state = State(initialValue: Live { BMKit.mv(id) })
    }

    var body: some View {
        let mv = state.value
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ZStack {
                        Color.black
                        VideoPlayer(player: player)
                        if mv?.streaming ?? true, (mv?.url ?? "").isEmpty {
                            ProgressView()
                                .tint(.white)
                        }
                        if let problem = mv?.streamProblem ?? mv?.problem, !problem.isEmpty {
                            Text(problem)
                                .foregroundStyle(.white)
                        }
                    }
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .accessibilityIdentifier("mv.video")
                    if let mv, mv.loaded {
                        details(mv)
                            .padding(.horizontal, 16)
                        if let related = mv.related, !related.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                SectionTitle(title: "相关视频")
                                ForEach(related) { item in
                                    Button {
                                        open(item.id)
                                    } label: {
                                        MvRow(mv: item)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                    }
                }
                .padding(.bottom, 24)
            }
            .themedPage(theme)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        if let previous = history.popLast() {
                            switchTo(previous)
                        } else {
                            dismiss()
                        }
                    } label: {
                        Icon(history.isEmpty ? .chevronDown : .arrowLeft, size: 22)
                    }
                    .accessibilityLabel(history.isEmpty ? "关闭" : "返回")
                    .accessibilityIdentifier("mv.close")
                }
            }
        }
        .task(id: current) {
            BMKit.pause()
            BMKit.openMv(current, resolution: 0)
            await state.follow(every: .milliseconds(250))
        }
        .onChange(of: mv?.url ?? "") { _, url in
            guard !url.isEmpty, url != loadedUrl, let address = URL(string: url) else {
                return
            }
            let time = loadedUrl.isEmpty ? CMTime.zero : player.currentTime()
            loadedUrl = url
            player.replaceCurrentItem(with: AVPlayerItem(url: address))
            if time > .zero {
                player.seek(to: time)
            }
            player.play()
        }
        .onDisappear {
            player.pause()
            player.replaceCurrentItem(with: nil)
        }
    }

    private func details(_ mv: MvState) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(mv.name ?? "")
                .font(.title3.weight(.bold))
                .foregroundStyle(theme.textPrimary)
            HStack(spacing: 6) {
                Button {
                    if let artist = mv.artistId, artist > 0 {
                        dismiss()
                        router.open(.artist(artist))
                    }
                } label: {
                    Text(mv.artist ?? "")
                        .font(.subheadline)
                        .foregroundStyle(theme.accentText)
                }
                .buttonStyle(.plain)
                Text([mv.published ?? "", (mv.plays ?? 0) > 0 ? "\(Format.count(mv.plays ?? 0)) 次播放" : ""]
                        .filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(theme.textMuted)
            }
            HStack(spacing: 10) {
                Button {
                    guard app.requireSignIn() else {
                        return
                    }
                    BMKit.subscribeMv(current, on: !(mv.subscribed ?? false))
                } label: {
                    Label((mv.subscribed ?? false) ? "已收藏" : "收藏 \(Format.count(Int64(mv.subscribers ?? 0)))",
                          lucide: (mv.subscribed ?? false) ? .check : .bookmark)
                        .font(.subheadline)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("mv.subscribe")
                Button {
                    dismiss()
                    router.open(.comments(CommentTarget(kind: .mv, id: current, title: mv.name ?? "MV")))
                } label: {
                    Label("评论 \(Format.count(Int64(mv.comments ?? 0)))", lucide: .comments)
                        .font(.subheadline)
                }
                .buttonStyle(.bordered)
                Spacer()
                if let resolutions = mv.resolutions, resolutions.count > 1 {
                    Menu {
                        ForEach(resolutions.sorted(by: >), id: \.self) { value in
                            Button {
                                BMKit.openMv(current, resolution: value)
                            } label: {
                                if value == mv.resolution {
                                    Label("\(value)P", lucide: .check)
                                } else {
                                    Text("\(value)P")
                                }
                            }
                        }
                    } label: {
                        Text("\(mv.resolution ?? 0)P")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(theme.surfaceRaised, in: Capsule())
                    }
                    .accessibilityLabel("清晰度")
                }
            }
            .tint(theme.textSecondary)
            if let description = mv.description, !description.isEmpty {
                Text(description)
                    .font(.footnote)
                    .foregroundStyle(theme.textMuted)
                    .lineLimit(5)
            }
        }
    }

    private func open(_ id: Int64) {
        history.append(current)
        switchTo(id)
    }

    private func switchTo(_ id: Int64) {
        player.pause()
        player.replaceCurrentItem(with: nil)
        loadedUrl = ""
        current = id
        state = Live { BMKit.mv(id) }
    }
}

struct MvLauncher: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let id: Int64

    var body: some View {
        Color.clear
            .onAppear {
                app.mv = id
                dismiss()
            }
    }
}
