import SwiftUI

struct LoadState: View {
    var loading: Bool
    var problem: String
    var empty: String = "暂无内容"
    var retry: (() -> Void)? = nil

    var body: some View {
        Group {
            if loading {
                ProgressView()
                    .controlSize(.large)
                    .accessibilityIdentifier("loading")
            } else if !problem.isEmpty {
                ContentUnavailableView {
                    Label("加载失败", lucide: .wifiOff)
                } description: {
                    Text(problem)
                } actions: {
                    if let retry {
                        Button("重试", action: retry)
                            .buttonStyle(.borderedProminent)
                    }
                }
            } else {
                ContentUnavailableView {
                    Label(empty, lucide: .music)
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 240)
    }
}

struct MoreFooter: View {
    var loading: Bool
    var more: Bool
    var problem: String = ""
    var load: () -> Void

    var body: some View {
        HStack {
            Spacer()
            if !problem.isEmpty {
                Button("加载失败，点击重试", action: load)
                    .font(.footnote)
            } else if loading || more {
                ProgressView()
                    .onAppear {
                        if more && !loading {
                            load()
                        }
                    }
            } else {
                Text("没有更多了")
                    .font(.footnote)
                    .foregroundStyle(.tertiary)
            }
            Spacer()
        }
        .padding(.vertical, 12)
        .listRowSeparator(.hidden)
    }
}

struct PlayAllButton: View {
    let songs: [Song]
    var title = "播放全部"
    var play: () -> Void

    var body: some View {
        Button(action: play) {
            HStack(spacing: 6) {
                Icon(.play, size: 16)
                Text("\(title) (\(songs.count))")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .fixedSize()
            }
                .padding(.horizontal, 16)
                .frame(minHeight: 38)
                .background(Color.brand, in: Capsule())
                .foregroundStyle(.white)
        }
        .buttonStyle(.plain)
        .disabled(songs.isEmpty)
        .accessibilityIdentifier("playAll")
    }
}

struct SignInPrompt: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    var message = "登录网易云音乐账号，同步你的歌单、红心和每日推荐"

    var body: some View {
        VStack(spacing: 14) {
            Icon(.userPlus, size: 44)
                .foregroundStyle(Color.brand)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button {
                app.showingLogin = true
            } label: {
                Text("立即登录")
                    .font(.headline)
                    .frame(maxWidth: 220)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("signIn")
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(theme.surfaceRaised, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
