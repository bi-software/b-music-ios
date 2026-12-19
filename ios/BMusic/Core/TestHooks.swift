#if DEBUG
import AVFoundation
import Foundation

@MainActor
enum TestHooks {
    static func apply() {
        let arguments = ProcessInfo.processInfo.arguments
        if let at = arguments.firstIndex(of: "-BMusicBarMode"), at + 1 < arguments.count {
            AppModel.shared.barDocked = arguments[at + 1] == "docked"
        }
        if let at = arguments.firstIndex(of: "-BMusicLyricMode"), at + 1 < arguments.count {
            AppModel.shared.lyricMotion = arguments[at + 1] == "motion"
        }
        if let at = arguments.firstIndex(of: "-BMusicPlaySearch"), at + 1 < arguments.count {
            let any = arguments[at + 1].hasPrefix("!")
            let query = any ? String(arguments[at + 1].dropFirst()) : arguments[at + 1]
            if query.hasPrefix("id:"), let id = Int64(query.dropFirst(3)) {
                AppModel.shared.play([Song(id: id, name: "", artists: "", artistIds: [], artistNames: [],
                                           translation: "", album: "", albumId: 0, mvId: 0, cover: "",
                                           durationMs: 0, vip: false, file: "")])
            } else {
                BMKit.search(query)
                BMKit.loadSearch(.songs)
                let listing = Live<SearchListing> { BMKit.searchListing(.songs) }
                Task {
                    for _ in 0..<300 {
                        try? await Task.sleep(for: .milliseconds(200))
                        listing.refresh()
                        guard let value = listing.value, value.query == query else {
                            continue
                        }
                        if let song = any ? value.songs.first : value.songs.first(where: { !$0.vip }) ?? value.songs.first {
                            print("BMusicPlaySearch: \(song.name) \(song.id)")
                            AppModel.shared.play([song])
                            return
                        }
                    }
                    print("BMusicPlaySearch: no results")
                }
            }
        }
        if let at = arguments.firstIndex(of: "-BMusicPlace"), at + 1 < arguments.count,
           let place = Place.all.first(where: { $0.identifier == arguments[at + 1] }) {
            AppModel.shared.router.place = place
        }
        if let at = arguments.firstIndex(of: "-BMusicRoute"), at + 1 < arguments.count {
            let routes: [String: Route] = ["settings": .settings, "downloads": .downloads, "local": .local,
                                           "collection": .collection, "cloud": .cloud, "messages": .messages,
                                           "account": .account, "myPodcasts": .myPodcasts, "follow": .follow,
                                           "daily": .daily, "radar": .radar, "recent": .recent]
            let value = arguments[at + 1]
            let parts = value.split(separator: ":", maxSplits: 1).map(String.init)
            if let route = routes[value] {
                AppModel.shared.router.open(route)
            } else if parts.count == 2, let id = Int64(parts[1]) {
                switch parts[0] {
                case "playlist": AppModel.shared.router.open(.playlist(id))
                case "album": AppModel.shared.router.open(.album(id))
                case "artist": AppModel.shared.router.open(.artist(id))
                case "comments":
                    AppModel.shared.router.open(.comments(CommentTarget(kind: .song, id: id, title: "评论")))
                case "thread":
                    AppModel.shared.router.open(.thread(MessagePeer(id: id, nickname: "私信测试", avatar: "")))
                case "song":
                    AppModel.shared.router.open(.song(Song(id: id, name: "", artists: "", artistIds: [],
                                                           artistNames: [], translation: "", album: "", albumId: 0,
                                                           mvId: 0, cover: "", durationMs: 0, vip: false, file: "")))
                default: break
                }
            }
        }
        if arguments.contains("-BMusicLocalTone"), let path = writeTone(seconds: 30) {
            let song = Song(id: 0, name: "测试音", artists: "B Music", artistIds: [], artistNames: ["B Music"],
                            translation: "", album: "", albumId: 0, mvId: 0, cover: "", durationMs: 30_000,
                            vip: false, file: path)
            AppModel.shared.play([song])
        }
        if arguments.contains("-BMusicShowPlayer") {
            AppModel.shared.showingPlayer = true
        }
    }

    static func fakeBroadcast() -> Bool {
        let arguments = ProcessInfo.processInfo.arguments
        guard let at = arguments.firstIndex(of: "-BMusicFakeBroadcast"), at + 1 < arguments.count else {
            return false
        }
        let query = arguments[at + 1]
        Task {
            await FakeBroadcast.run(query)
        }
        return true
    }

    private static func writeTone(seconds: Double) -> String? {
        let rate = 44_100.0
        guard let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(rate * seconds)),
              let channels = buffer.floatChannelData else {
            return nil
        }
        buffer.frameLength = buffer.frameCapacity
        for frame in 0..<Int(buffer.frameLength) {
            let sample = 0.1 * Float(sin(2 * Double.pi * 440 * Double(frame) / rate))
            channels[0][frame] = sample
            channels[1][frame] = sample
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("tone.m4a")
        try? FileManager.default.removeItem(at: url)
        let settings: [String: Any] = [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: rate, AVNumberOfChannelsKey: 2]
        do {
            let file = try AVAudioFile(forWriting: url, settings: settings, commonFormat: .pcmFormatFloat32,
                                       interleaved: false)
            try file.write(from: buffer)
        } catch {
            return nil
        }
        return url.path
    }
}
#endif

enum LyricClock {
    private static let override: (start: Double, from: Date)? = {
        let arguments = ProcessInfo.processInfo.arguments
        guard let at = arguments.firstIndex(of: "-BMusicLyricClock"), at + 1 < arguments.count,
              let start = Double(arguments[at + 1]) else {
            return nil
        }
        return (start, Date())
    }()

    static func milliseconds() -> Double {
        if let override {
            return override.start + Date().timeIntervalSince(override.from) * 1000
        }
        return BMKit.position() * 1000
    }
}
