import SwiftUI
import UniformTypeIdentifiers

struct CollectionView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    @State private var tab = 0
    @State private var albums = Live<Paged<AlbumSummary>>(BMKit.collectedAlbums)
    @State private var artists = Live<Paged<ArtistSummary>>(BMKit.collectedArtists)
    @State private var mvs = Live<Paged<MvSummary>>(BMKit.collectedMvs)

    var body: some View {
        List {
            Chips(options: [(0, "专辑"), (1, "歌手"), (2, "MV")], selection: $tab, identifier: "collection")
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            if !app.signedIn {
                SignInPrompt()
                    .listRowBackground(Color.clear)
            } else {
                switch tab {
                case 0:
                    if let state = albums.value {
                        ForEach(state.items) { album in
                            NavigationLink(value: Route.album(album.id)) {
                                AlbumRow(album: album)
                            }
                            .themedRow(theme)
                        }
                        footer(state, empty: "还没有收藏专辑") { BMKit.moreCollectedAlbums() }
                    }
                case 1:
                    if let state = artists.value {
                        ForEach(state.items) { artist in
                            NavigationLink(value: Route.artist(artist.id)) {
                                ArtistRow(artist: artist)
                            }
                            .themedRow(theme)
                        }
                        footer(state, empty: "还没有关注歌手") { BMKit.moreCollectedArtists() }
                    }
                default:
                    if let state = mvs.value {
                        ForEach(state.items) { mv in
                            Button {
                                app.mv = mv.id
                            } label: {
                                MvRow(mv: mv)
                            }
                            .buttonStyle(.plain)
                            .themedRow(theme)
                        }
                        footer(state, empty: "还没有收藏 MV") { BMKit.moreCollectedMvs() }
                    }
                }
            }
        }
        .themedList(theme)
        .navigationTitle("我的收藏")
        .refreshable {
            BMKit.refreshCollection()
            await albums.wait { !$0.loading }
        }
        .task {
            await withTaskGroup(of: Void.self) { group in
                group.addTask { await albums.follow() }
                group.addTask { await artists.follow() }
                group.addTask { await mvs.follow() }
            }
        }
    }

    @ViewBuilder
    private func footer<Item>(_ state: Paged<Item>, empty: String, more: @escaping () -> Void) -> some View {
        if state.items.isEmpty {
            LoadState(loading: state.loading || state.more, problem: state.problem, empty: empty)
                .listRowBackground(Color.clear)
        } else {
            MoreFooter(loading: state.loading, more: state.more, problem: state.problem, load: more)
                .listRowBackground(Color.clear)
        }
    }
}

struct MvRow: View {
    @Environment(\.theme) private var theme
    let mv: MvSummary

    var body: some View {
        HStack(spacing: 12) {
            CoverImage(url: mv.cover, size: 240, corner: 6)
                .aspectRatio(16 / 9, contentMode: .fit)
                .frame(width: 112)
                .overlay(alignment: .bottomTrailing) {
                    if mv.durationMs > 0 {
                        Text(Format.duration(milliseconds: mv.durationMs))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 4)
                            .background(.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 3))
                            .padding(4)
                    }
                }
            VStack(alignment: .leading, spacing: 4) {
                Text(mv.name)
                    .foregroundStyle(theme.textPrimary)
                    .lineLimit(2)
                Text([mv.artist, mv.plays > 0 ? "\(Format.count(mv.plays)) 次播放" : ""].filter { !$0.isEmpty }
                        .joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(theme.textMuted)
                    .lineLimit(1)
            }
        }
        .contentShape(Rectangle())
    }
}

struct CloudView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    @State private var cloud = Live<CloudState>(BMKit.cloud)
    @State private var importing = false

    var body: some View {
        List {
            if !app.signedIn {
                SignInPrompt()
                    .listRowBackground(Color.clear)
            } else if let state = cloud.value {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("已用 \(Bytes.text(state.used)) / \(Bytes.text(state.capacity))")
                                .font(.subheadline)
                                .foregroundStyle(theme.textSecondary)
                            Spacer()
                            Text("\(state.count) 首")
                                .font(.subheadline)
                                .foregroundStyle(theme.textMuted)
                        }
                        ProgressView(value: state.capacity > 0 ? Double(state.used) / Double(state.capacity) : 0)
                        HStack {
                            PlayAllButton(songs: state.items.map(\.song)) {
                                app.play(state.items.map(\.song))
                            }
                            Spacer()
                            if state.uploading > 0 {
                                ProgressView()
                                Text("正在上传 \(state.uploading) 首")
                                    .font(.caption)
                                    .foregroundStyle(theme.textMuted)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                    .listRowBackground(Color.clear)
                }
                Section {
                    ForEach(Array(state.items.enumerated()), id: \.element.id) { index, item in
                        SongRow(song: item.song) {
                            app.play(state.items.map(\.song), at: index)
                        }
                        .swipeActions {
                            Button(role: .destructive) {
                                BMKit.remove(fromCloud: item.cloudId)
                            } label: {
                                Label("删除", lucide: .trash)
                            }
                        }
                        .themedRow(theme)
                    }
                    if state.items.isEmpty {
                        LoadState(loading: state.loading || state.more, problem: state.problem, empty: "网盘里还没有歌曲")
                            .listRowBackground(Color.clear)
                    } else {
                        MoreFooter(loading: state.loading, more: state.more, problem: state.problem) {
                            BMKit.moreCloud()
                        }
                        .listRowBackground(Color.clear)
                    }
                }
            }
        }
        .themedList(theme)
        .navigationTitle("音乐网盘")
        .toolbar {
            if app.signedIn {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        importing = true
                    } label: {
                        Icon(.upload, size: 20)
                    }
                    .accessibilityLabel("上传歌曲")
                }
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.audio], allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result else {
                return
            }
            let paths = Imported.copy(urls, into: FileManager.default.temporaryDirectory
                .appendingPathComponent("upload", isDirectory: true))
            if !paths.isEmpty {
                BMKit.upload(toCloud: paths)
                app.say("开始上传 \(paths.count) 首")
            }
        }
        .refreshable {
            BMKit.refreshCloud()
            await cloud.wait { !$0.loading }
        }
        .task {
            await cloud.follow()
        }
    }
}

enum Imported {
    static func copy(_ urls: [URL], into folder: URL) -> [String] {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var paths: [String] = []
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer {
                if scoped {
                    url.stopAccessingSecurityScopedResource()
                }
            }
            let target = folder.appendingPathComponent(url.lastPathComponent)
            try? FileManager.default.removeItem(at: target)
            if (try? FileManager.default.copyItem(at: url, to: target)) != nil {
                paths.append(target.path)
            }
        }
        return paths
    }
}

struct DownloadsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    @State private var downloads = Live<DownloadsState>(BMKit.downloads)

    var body: some View {
        List {
            if let state = downloads.value {
                let active = state.tasks.filter(\.active)
                let done = state.tasks.filter { $0.state == "done" }
                let failed = state.tasks.filter { $0.state == "failed" || $0.state == "cancelled" }
                if state.tasks.isEmpty {
                    ContentUnavailableView {
                        Label("没有下载任务", lucide: .download)
                    } description: {
                        Text("在歌曲、歌单或专辑的菜单里选择“下载”。下载的文件保存在“文件”App 的 B Music › Music › B Music 中，也会出现在本地音乐里。")
                    }
                    .listRowBackground(Color.clear)
                }
                if !active.isEmpty {
                    Section("正在下载 · \(Bytes.text(Int64(state.speed)))/s") {
                        ForEach(active) { task in
                            DownloadRow(task: task)
                                .swipeActions {
                                    Button(role: .destructive) {
                                        BMKit.cancelDownload(task.id)
                                    } label: {
                                        Label("取消", lucide: .close)
                                    }
                                }
                                .themedRow(theme)
                        }
                    }
                }
                if !failed.isEmpty {
                    Section("未完成") {
                        ForEach(failed) { task in
                            DownloadRow(task: task)
                                .swipeActions {
                                    Button {
                                        BMKit.retryDownload(task.id)
                                    } label: {
                                        Label("重试", lucide: .retry)
                                    }
                                    Button(role: .destructive) {
                                        BMKit.removeDownload(task.id)
                                    } label: {
                                        Label("移除", lucide: .trash)
                                    }
                                }
                                .themedRow(theme)
                        }
                    }
                }
                if !done.isEmpty {
                    Section("已下载") {
                        ForEach(Array(done.enumerated()), id: \.element.id) { index, task in
                            SongRow(song: playable(task)) {
                                app.play(done.map(playable), at: index)
                            }
                            .swipeActions {
                                Button(role: .destructive) {
                                    BMKit.removeDownload(task.id)
                                } label: {
                                    Label("移除记录", lucide: .trash)
                                }
                            }
                            .themedRow(theme)
                        }
                    }
                }
            }
        }
        .themedList(theme)
        .navigationTitle("下载管理")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        BMKit.clearFinishedDownloads()
                    } label: {
                        Label("清除已完成", lucide: .trash)
                    }
                } label: {
                    Icon(.ellipsis, size: 20)
                }
            }
        }
        .task {
            await downloads.follow(every: .milliseconds(400))
        }
    }

    private func playable(_ task: DownloadTask) -> Song {
        var song = task.song
        if !task.path.isEmpty {
            song.file = task.path
        }
        return song
    }
}

private struct DownloadRow: View {
    @Environment(\.theme) private var theme
    let task: DownloadTask

    var body: some View {
        HStack(spacing: 12) {
            CoverImage(url: task.song.cover, size: 120, corner: 6)
                .frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 4) {
                Text(task.song.name)
                    .foregroundStyle(theme.textPrimary)
                    .lineLimit(1)
                if task.active {
                    ProgressView(value: task.fraction)
                    Text(status)
                        .font(.caption2)
                        .foregroundStyle(theme.textMuted)
                } else {
                    Text(task.error.isEmpty ? status : task.error)
                        .font(.caption)
                        .foregroundStyle(task.state == "failed" ? theme.danger : theme.textMuted)
                        .lineLimit(1)
                }
            }
        }
    }

    private var status: String {
        switch task.state {
        case "queued": return "等待中"
        case "resolving": return "获取下载地址"
        case "running": return "\(Bytes.text(task.done)) / \(Bytes.text(task.total)) · \(Bytes.text(Int64(task.speed)))/s"
        case "tagging": return "写入标签"
        case "failed": return "下载失败"
        case "cancelled": return "已取消"
        default: return task.song.artists
        }
    }
}

struct LocalMusicView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    @State private var local = Live<LocalMusicState>(BMKit.localMusic)
    @State private var importing = false
    @State private var query = ""

    var body: some View {
        List {
            if let state = local.value {
                let songs = filtered(state.songs)
                Section {
                    HStack {
                        PlayAllButton(songs: songs) {
                            app.play(songs)
                        }
                        Spacer()
                        if state.scanning {
                            ProgressView()
                            Text("正在扫描 \(state.found)")
                                .font(.caption)
                                .foregroundStyle(theme.textMuted)
                        }
                    }
                    .listRowBackground(Color.clear)
                }
                Section {
                    ForEach(Array(songs.enumerated()), id: \.offset) { index, song in
                        SongRow(song: song) {
                            app.play(songs, at: index)
                        }
                        .themedRow(theme)
                    }
                    if state.songs.isEmpty && !state.scanning {
                        ContentUnavailableView {
                            Label("没有本地音乐", lucide: .folderOpen)
                        } description: {
                            Text("把音乐文件放进“文件”App 的 B Music › Music 文件夹，或点右上角导入。下载的歌曲也会出现在这里。")
                        }
                        .listRowBackground(Color.clear)
                    }
                }
            }
        }
        .themedList(theme)
        .searchable(text: $query, prompt: "搜索本地音乐")
        .navigationTitle("本地音乐")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    importing = true
                } label: {
                    Icon(.importIcon, size: 20)
                }
                .accessibilityLabel("导入音乐")
                Button {
                    BMKit.refreshLocalMusic()
                } label: {
                    Icon(.refresh, size: 20)
                }
                .accessibilityLabel("重新扫描")
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.audio], allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result else {
                return
            }
            let paths = Imported.copy(urls, into: URL(fileURLWithPath: BMKit.musicFolder()))
            if !paths.isEmpty {
                app.say("已导入 \(paths.count) 首")
                BMKit.refreshLocalMusic()
            }
        }
        .refreshable {
            BMKit.refreshLocalMusic()
        }
        .task {
            if !(local.value?.scanned ?? false) {
                BMKit.refreshLocalMusic()
            }
            await local.follow(every: .milliseconds(400))
        }
    }

    private func filtered(_ songs: [Song]) -> [Song] {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else {
            return songs
        }
        return songs.filter { $0.name.localizedCaseInsensitiveContains(text) ||
            $0.artists.localizedCaseInsensitiveContains(text) || $0.album.localizedCaseInsensitiveContains(text) }
    }
}
