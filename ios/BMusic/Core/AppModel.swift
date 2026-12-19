import AVFoundation
import Foundation
import Observation
import UIKit

@MainActor
@Observable
final class AppModel {
    static let shared = AppModel()

    let player = Live<PlayerState>(BMKit.player)
    let account = Live<AccountState>(BMKit.account)
    let library = Live<LibraryState>(BMKit.library)
    let settings = Live<SettingsState>(BMKit.settings)
    let counts = Live<MessageCounts>(BMKit.messageCounts)
    let together = Live<TogetherState>(BMKit.together)
    let theme = ThemeStore.shared
    let router = Router()

    var showingPlayer = false
    var showingLogin = false
    var showingQueue = false
    var playlistPicker: [Song]?
    var sharing: ShareTarget?
    var showingRecognizer = false
    var showingTogether = false
    var showingCreatePlaylist = false
    var mv: Int64?
    var chatting = false
    var barDocked = false {
        didSet { if barDocked != oldValue { BMKit.setText("playerBarMode", value: barDocked ? "docked" : "floating") } }
    }
    var barTint = true {
        didSet { if barTint != oldValue { BMKit.setFlag("playerBarTint", on: barTint) } }
    }
    var lyricTranslation = true {
        didSet { if lyricTranslation != oldValue { BMKit.setFlag("lyricTranslation", on: lyricTranslation) } }
    }
    var lyricMotion = false {
        didSet { if lyricMotion != oldValue { BMKit.setLyricMode(lyricMotion ? "motion" : "scroll") } }
    }
    var scrollFont = LyricFont.standard {
        didSet { if scrollFont != oldValue { BMKit.setText("iosLyricFontScroll", value: scrollFont.rawValue) } }
    }
    var motionFont = LyricFont.standard {
        didSet { if motionFont != oldValue { BMKit.setText("iosLyricFontMotion", value: motionFont.rawValue) } }
    }
    var hideCommunity = false {
        didSet {
            if hideCommunity != oldValue {
                BMKit.setFlag("hideCommunity", on: hideCommunity)
            }
        }
    }
    var notice: String?

    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var ticks = 0
    @ObservationIgnored private var resumeAfterInterruption = false
    @ObservationIgnored private var noticeTask: Task<Void, Never>?

    private init() {}

    var signedIn: Bool { account.value?.signedIn ?? false }

    func start() {
        guard timer == nil else {
            return
        }
        configureAudioSession()
        router.willOpen = { [unowned self] in
            showingPlayer = false
            showingQueue = false
            showingRecognizer = false
            showingTogether = false
            mv = nil
        }
        BMKit.start()
        Lucide.register()
        theme.load()
        hideCommunity = BMKit.flag("hideCommunity", fallback: false)
        barDocked = BMKit.text("playerBarMode", fallback: "floating") == "docked"
        barTint = BMKit.flag("playerBarTint", fallback: true)
        lyricTranslation = BMKit.flag("lyricTranslation", fallback: true)
        lyricMotion = BMKit.lyricMode() == "motion"
        scrollFont = LyricFont(rawValue: BMKit.text("iosLyricFontScroll", fallback: "")) ?? .standard
        motionFont = LyricFont(rawValue: BMKit.text("iosLyricFontMotion", fallback: "")) ?? .standard
        scrollFont.prepare()
        motionFont.prepare()
        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { _ in
            MainActor.assumeIsolated {
                AppModel.shared.tick()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        tick()
        #if DEBUG
        TestHooks.apply()
        #endif
    }

    private func tick() {
        BMKit.poll()
        ticks += 1
        if ticks % 3 == 1 {
            player.refresh()
            account.refresh()
            library.refresh()
            settings.refresh()
        }
        if ticks % 15 == 7 {
            if signedIn {
                counts.refresh()
                together.refresh()
            }
            let data = BMKit.takeNotices()
            if data.count > 2, let toasts = try? JSONDecoder().decode([Toast].self, from: data),
               let last = toasts.last {
                say(last.text)
            }
        }
    }

    func say(_ text: String) {
        notice = text
        noticeTask?.cancel()
        noticeTask = Task {
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled {
                notice = nil
            }
        }
    }

    func play(_ songs: [Song], at index: Int = 0) {
        guard !songs.isEmpty, let data = try? JSONEncoder().encode(songs) else {
            return
        }
        BMKit.play(data, index: index)
        player.refresh()
    }

    func playNext(_ songs: [Song]) {
        guard !songs.isEmpty, let data = try? JSONEncoder().encode(songs) else {
            return
        }
        BMKit.playNext(data)
        say(songs.count == 1 ? "已添加到下一首播放" : "已添加 \(songs.count) 首到下一首播放")
    }

    func toggleLike(_ song: Song) {
        guard requireSignIn() else {
            return
        }
        let on = !BMKit.likes(song.id)
        BMKit.like(song.id, on: on)
        say(on ? "已添加到我喜欢的音乐" : "已取消喜欢")
    }

    var togetherActive: Bool {
        signedIn && (together.value.map { $0.stage != "idle" } ?? false)
    }

    func download(_ songs: [Song]) {
        let online = songs.filter { $0.id > 0 }
        guard !online.isEmpty, let data = try? JSONEncoder().encode(online) else {
            return
        }
        BMKit.download(data)
        say(online.count == 1 ? "已加入下载" : "已加入下载：\(online.count) 首")
    }

    func share(_ target: ShareTarget) {
        guard requireSignIn() else {
            return
        }
        sharing = target
    }

    func addToPlaylist(_ songs: [Song]) {
        guard requireSignIn() else {
            return
        }
        playlistPicker = songs
    }

    @discardableResult
    func requireSignIn() -> Bool {
        if signedIn {
            return true
        }
        showingLogin = true
        return false
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, policy: .longFormAudio)
        let center = NotificationCenter.default
        center.addObserver(forName: AVAudioSession.interruptionNotification, object: session, queue: .main) { note in
            let type = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt)
                .flatMap(AVAudioSession.InterruptionType.init(rawValue:))
            let options = (note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt)
                .map(AVAudioSession.InterruptionOptions.init(rawValue:)) ?? []
            MainActor.assumeIsolated {
                AppModel.shared.interrupted(type, resume: options.contains(.shouldResume))
            }
        }
        center.addObserver(forName: AVAudioSession.routeChangeNotification, object: session, queue: .main) { note in
            let reason = (note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt)
                .flatMap(AVAudioSession.RouteChangeReason.init(rawValue:))
            if reason == .oldDeviceUnavailable {
                MainActor.assumeIsolated {
                    BMKit.pause()
                }
            }
        }
    }

    private func interrupted(_ type: AVAudioSession.InterruptionType?, resume: Bool) {
        switch type {
        case .began:
            resumeAfterInterruption = BMKit.playing()
            BMKit.pause()
        case .ended:
            try? AVAudioSession.sharedInstance().setActive(true)
            if resume && resumeAfterInterruption {
                BMKit.resume()
            }
            resumeAfterInterruption = false
        default:
            break
        }
    }
}

struct ShareTarget: Identifiable, Hashable {
    var kind: Int
    var id: Int64
    var title: String
    var cover: String

    var link: URL {
        let path = kind == 1 ? "playlist" : kind == 2 ? "album" : "song"
        return URL(string: "https://music.163.com/\(path)?id=\(id)")!
    }
}
