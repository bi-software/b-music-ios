import Foundation

struct Song: Codable, Hashable, Identifiable {
    var id: Int64
    var name: String
    var artists: String
    var artistIds: [Int64]
    var artistNames: [String]
    var translation: String
    var album: String
    var albumId: Int64
    var mvId: Int64
    var cover: String
    var durationMs: Int64
    var vip: Bool
    var file: String

    var subtitle: String {
        album.isEmpty ? artists : "\(artists) · \(album)"
    }
}

struct PlaylistSummary: Codable, Hashable, Identifiable {
    var id: Int64
    var name: String
    var cover: String
    var creator: String
    var creatorId: Int64
    var tracks: Int
    var plays: Int64
}

struct AlbumSummary: Codable, Hashable, Identifiable {
    var id: Int64
    var name: String
    var artists: String
    var cover: String
    var tracks: Int
    var published: Int64
}

struct ArtistSummary: Codable, Hashable, Identifiable {
    var id: Int64
    var name: String
    var avatar: String
    var alias: String
    var songs: Int
    var albums: Int
}

struct UserSummary: Codable, Hashable, Identifiable {
    var id: Int64
    var nickname: String
    var avatar: String
    var signature: String
}

struct ShelfPlaylist: Codable, Hashable, Identifiable {
    var id: Int64
    var name: String
    var cover: String
}

struct AccountState: Codable, Equatable {
    var signedIn: Bool
    var restoring: Bool
    var userId: Int64
    var nickname: String
    var avatar: String
    var detail: String
    var membership: String
    var vipLevel: Int
    var membershipExpire: Int64

    var membershipLabel: String? {
        switch membership {
        case "svip": return "SVIP"
        case "vip": return "VIP"
        case "package": return "音乐包"
        default: return nil
        }
    }
}

struct LoginState: Codable, Equatable {
    var busy: Bool
    var problem: String
    var sending: Bool
    var cooldown: Int
}

struct HomeSection: Codable, Hashable, Identifiable {
    var code: String
    var title: String
    var playlists: [PlaylistSummary]
    var songs: [Song]

    var id: String { code.isEmpty ? title : code }
}

struct HomeState: Codable {
    var loading: Bool
    var loaded: Bool
    var problem: String
    var sections: [HomeSection]
}

struct DailyState: Codable {
    var loading: Bool
    var loaded: Bool
    var problem: String
    var day: Int
    var songs: [Song]
}

struct RadarState: Codable {
    var name: String
    var cover: String
    var hint: String
    var loading: Bool
    var loaded: Bool
    var songs: [Song]
}

struct ChartPreview: Codable, Hashable {
    var name: String
    var artist: String
}

struct Chart: Codable, Hashable, Identifiable {
    var id: Int64
    var name: String
    var cover: String
    var update: String
    var plays: Int64
    var preview: [ChartPreview]
}

struct ChartsState: Codable {
    var loading: Bool
    var loaded: Bool
    var problem: String
    var official: [Chart]
    var others: [Chart]
}

struct PlazaState: Codable {
    var loading: Bool
    var more: Bool
    var problem: String
    var playlists: [PlaylistSummary]
}

struct LatestAlbumsState: Codable {
    var loading: Bool
    var more: Bool
    var problem: String
    var albums: [AlbumSummary]
}

struct LibraryState: Codable, Equatable {
    var created: [ShelfPlaylist]
    var subscribed: [ShelfPlaylist]
    var liked: Int64
}

struct PlaylistDetail: Codable {
    var id: Int64
    var name: String
    var cover: String
    var description: String
    var tags: [String]
    var secret: Bool
    var creator: String
    var creatorAvatar: String
    var creatorId: Int64
    var plays: Int64
    var created: Int64
    var trackCount: Int
    var commentCount: Int
    var subscribedCount: Int64
    var tracks: [Song]
    var loading: Bool
    var loaded: Bool
    var fetching: Bool
    var more: Bool
    var problem: String
}

struct AlbumDetail: Codable {
    var id: Int64
    var name: String
    var cover: String
    var description: String
    var company: String
    var kind: String
    var artists: String
    var artistIds: [Int64]
    var artistNames: [String]
    var published: Int64
    var size: Int
    var comments: Int
    var subscribed: Bool
    var subscribers: Int64
    var tracks: [Song]
    var loading: Bool
    var loaded: Bool
    var problem: String
}

struct ArtistDetail: Codable {
    var id: Int64
    var name: String
    var alias: String
    var avatar: String
    var cover: String
    var brief: String
    var identity: String
    var songCount: Int
    var albumCount: Int
    var mvCount: Int
    var followed: Bool
    var songs: [Song]
    var loading: Bool
    var loaded: Bool
    var problem: String
}

struct ArtistAlbums: Codable {
    var albums: [AlbumSummary]
    var more: Bool
    var loading: Bool
    var problem: String
}

struct HotWord: Codable, Hashable {
    var word: String
    var note: String
    var marked: Bool
}

struct SearchHot: Codable {
    var words: [HotWord]
    var hintWord: String
    var hintQuery: String
}

struct SearchSuggest: Codable {
    var searching: Bool
    var problem: String
    var suggestions: [String]
    var songs: [Song]
    var artists: [ArtistSummary]
    var albums: [AlbumSummary]
    var playlists: [PlaylistSummary]
}

struct SearchListing: Codable {
    var query: String
    var songs: [Song]
    var playlists: [PlaylistSummary]
    var albums: [AlbumSummary]
    var artists: [ArtistSummary]
    var users: [UserSummary]
    var podcasts: [PodcastSummary]?
    var mvs: [MvSummary]?
    var voices: [VoiceSummary]?
    var more: Bool
    var loading: Bool
    var started: Bool
    var problem: String
}

struct QualityOption: Codable, Hashable {
    var name: String
    var allowed: Bool
}

enum PlayMode: Int, CaseIterable {
    case order, loop, single, shuffle, heart, roam

    var title: String {
        switch self {
        case .order: return "顺序播放"
        case .loop: return "列表循环"
        case .single: return "单曲循环"
        case .shuffle: return "随机播放"
        case .heart: return "心动模式"
        case .roam: return "漫游模式"
        }
    }

    var symbol: String {
        switch self {
        case .order: return "arrow.right"
        case .loop: return "repeat"
        case .single: return "repeat.1"
        case .shuffle: return "shuffle"
        case .heart: return "heart.circle"
        case .roam: return "dot.radiowaves.left.and.right"
        }
    }

    static let cycle: [PlayMode] = [.order, .loop, .single, .shuffle]
}

struct PlayerState: Codable, Equatable {
    var state: String
    var waiting: Bool
    var song: Song?
    var index: Int
    var count: Int
    var buffered: Float
    var mode: Int
    var modeName: String
    var quality: Int
    var qualities: [QualityOption]
    var level: String
    var trial: Bool
    var liked: Bool
    var likes: String
    var volume: Float
    var speed: Double

    var playing: Bool { state == "playing" }
    var loading: Bool { state == "loading" || waiting }
    var playMode: PlayMode { PlayMode(rawValue: mode) ?? .order }
}

struct SettingsState: Codable, Equatable {
    var quality: Int
    var unblock: Bool
    var fade: Bool
    var automix: Bool
    var volumeBalance: Bool
    var previousRestarts: Bool
    var speed: Double
    var lyricScript: Int
    var lyricPriority: Int
    var roamTaste: Int
    var downloadQuality: Int
    var lyricTranslation: Bool
    var fixFuck: Bool
    var lyricMode: String
}

struct LyricWord: Codable, Hashable {
    var start: Int
    var duration: Int
    var text: String
}

struct LyricLine: Codable, Hashable {
    var start: Int
    var duration: Int
    var text: String
    var translation: String
    var roman: String
    var interlude: Bool
    var credit: Bool
    var duet: Bool
    var background: String
    var backgroundWords: [LyricWord]?
    var backgroundTranslation: String?
    var words: [LyricWord]
}

struct LyricsState: Codable {
    var state: String
    var song: Int64
    var synced: Bool
    var dynamic: Bool
    var translated: Bool
    var revision: UInt
    var lines: [LyricLine]

    func lineIndex(at milliseconds: Int) -> Int? {
        guard synced, !lines.isEmpty, milliseconds >= lines[0].start else { return nil }
        var low = 0
        var high = lines.count - 1
        while low < high {
            let middle = (low + high + 1) / 2
            if lines[middle].start <= milliseconds {
                low = middle
            } else {
                high = middle - 1
            }
        }
        return low
    }
}

struct Comment: Codable, Hashable, Identifiable {
    var id: Int64
    var userId: Int64
    var nickname: String
    var avatar: String
    var content: String
    var when: String
    var time: Int64
    var location: String
    var likes: Int64
    var liked: Bool
    var replies: Int
    var replyTo: String
    var target: Int64?
}

struct CommentThread: Codable {
    var items: [Comment]
    var total: Int
    var more: Bool
    var loading: Bool
    var posting: Bool
    var problem: String
}

struct PlayedSong: Codable, Hashable {
    var song: Song
    var playedAt: Int64
}

struct RecentState: Codable {
    var items: [PlayedSong]
    var loading: Bool
    var loaded: Bool
    var problem: String
}

struct SongFact: Codable, Hashable {
    var title: String
    var values: [String]
}

struct SongInfoState: Codable {
    var facts: [SongFact]
    var similar: [Song]
    var playlists: [PlaylistSummary]
    var loading: Bool
    var loaded: Bool
    var problem: String
}
