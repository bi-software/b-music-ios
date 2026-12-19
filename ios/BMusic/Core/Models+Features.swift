import Foundation

struct Toast: Codable, Equatable {
    var kind: String
    var text: String
}

struct MvSummary: Codable, Hashable, Identifiable {
    var id: Int64
    var name: String
    var artist: String
    var artistId: Int64
    var cover: String
    var plays: Int64
    var durationMs: Int64
    var published: String
}

struct PodcastSummary: Codable, Hashable, Identifiable {
    var id: Int64
    var name: String
    var cover: String
    var host: String
    var description: String
    var programs: Int
    var subscribers: Int64
}

struct VoiceSummary: Codable, Hashable, Identifiable {
    var id: Int64
    var name: String
    var cover: String
    var host: String
    var durationMs: Int64
}

struct Radio: Codable, Hashable, Identifiable {
    var id: Int64
    var name: String
    var cover: String
    var host: String
    var hostId: Int64
    var category: String
    var description: String
    var hint: String
    var programs: Int
    var subscribers: Int64
    var plays: Int64
    var subscribed: Bool
}

struct Program: Codable, Hashable, Identifiable {
    var id: Int64
    var name: String
    var cover: String
    var description: String
    var created: Int64
    var durationMs: Int64
    var listeners: Int64
    var serial: Int
    var song: Song
    var radio: String
    var radioId: Int64
}

struct PodcastSection: Codable, Hashable, Identifiable {
    var title: String
    var radios: [Radio]
    var id: String { title }
}

struct PodcastCategory: Codable, Hashable, Identifiable {
    var id: Int64
    var name: String
}

struct PodcastDiscoverState: Codable {
    var sections: [PodcastSection]
    var categories: [PodcastCategory]
    var loading: Bool
    var loaded: Bool
    var problem: String
}

struct RadioListing: Codable {
    var radios: [Radio]
    var more: Bool
    var loading: Bool
    var problem: String
}

struct PodcastDetail: Codable {
    var radio: Radio
    var programs: [Program]
    var total: Int
    var more: Bool
    var loading: Bool
    var loaded: Bool
    var listing: Bool
    var problem: String
    var listProblem: String
}

struct VoicesState: Codable {
    var items: [Program]
    var loading: Bool
    var loaded: Bool
    var problem: String
}

struct EventPicture: Codable, Hashable {
    var url: String
    var square: String
    var width: Int
    var height: Int
}

struct EventItem: Codable, Hashable, Identifiable {
    var id: Int64
    var type: Int
    var time: Int64
    var userId: Int64
    var nickname: String
    var avatar: String
    var action: String
    var message: String
    var location: String
    var thread: String
    var likes: Int
    var comments: Int
    var shares: Int
    var liked: Bool
    var pictures: [EventPicture]
    var resource: String
    var resourceId: Int64
    var resourceName: String
    var resourceCover: String
    var resourceDetail: String
    var song: Song
    var forwardUser: String
    var forwardMessage: String
}

struct EventFeed: Codable {
    var items: [EventItem]
    var more: Bool
    var loading: Bool
    var posting: Bool
    var problem: String
}

struct Paged<Item: Codable & Hashable>: Codable {
    var items: [Item]
    var total: Int
    var more: Bool
    var loading: Bool
    var problem: String
}

struct CloudItem: Codable, Hashable, Identifiable {
    var song: Song
    var fileName: String
    var size: Int64
    var bitrate: Int64
    var added: Int64
    var cloudId: Int64
    var id: Int64 { cloudId }
}

struct CloudState: Codable {
    var items: [CloudItem]
    var count: Int
    var used: Int64
    var capacity: Int64
    var uploading: Int
    var more: Bool
    var loading: Bool
    var problem: String
}

struct DownloadTask: Codable, Hashable, Identifiable {
    var id: UInt64
    var song: Song
    var state: String
    var done: Int64
    var total: Int64
    var speed: Double
    var quality: Int
    var path: String
    var error: String
    var finished: Int64

    var active: Bool { ["queued", "resolving", "running", "tagging"].contains(state) }
    var fraction: Double { total > 0 ? min(1, Double(done) / Double(total)) : 0 }
}

struct DownloadsState: Codable {
    var tasks: [DownloadTask]
    var speed: Double
    var naming: Int
    var grouping: Int
    var folder: String
}

struct LocalMusicState: Codable {
    var songs: [Song]
    var sizes: [Int64]
    var scanning: Bool
    var scanned: Bool
    var found: Int
    var revision: Int
}

struct MessageContent: Codable, Hashable {
    var type: Int
    var text: String
    var title: String
    var kind: String
    var resource: Int64
    var name: String
    var detail: String
    var cover: String
    var link: String
    var web: String
    var preview: String
}

struct Conversation: Codable, Hashable, Identifiable {
    var user: Int64
    var nickname: String
    var avatar: String
    var time: Int64
    var preview: String
    var unread: Int
    var id: Int64 { user }
}

struct InboxState: Codable {
    var items: [Conversation]
    var more: Bool
    var loading: Bool
    var loaded: Bool
    var problem: String
}

struct ChatMessage: Codable, Hashable, Identifiable {
    var id: Int64
    var time: Int64
    var mine: Bool
    var content: MessageContent
}

struct ThreadState: Codable {
    var user: Int64
    var nickname: String
    var avatar: String
    var messages: [ChatMessage]
    var more: Bool
    var loading: Bool
    var loaded: Bool
    var sending: Bool
    var revision: Int
    var problem: String
}

struct NoticeItem: Codable, Hashable, Identifiable {
    var key: String
    var time: Int64
    var user: Int64
    var nickname: String
    var avatar: String
    var action: String
    var text: String
    var quote: String
    var subject: String
    var cover: String
    var target: String
    var resource: Int64
    var id: String { key }
}

struct NoticeFeed: Codable {
    var items: [NoticeItem]
    var more: Bool
    var loading: Bool
    var loaded: Bool
    var problem: String
}

struct MessageCounts: Codable, Equatable {
    var messages: Int
    var comments: Int
    var mentions: Int
    var notices: Int
    var unread: Int
}

struct UserDetail: Codable {
    var id: Int64
    var nickname: String
    var avatar: String
    var background: String
    var signature: String
    var level: Int
    var gender: Int
    var birthday: Int64
    var province: Int
    var city: Int
    var follows: Int
    var fans: Int
    var playlistCount: Int
    var listened: Int64
    var artistId: Int64
    var followed: Bool
    var loading: Bool
    var loaded: Bool
    var problem: String
}

struct UserPlaylists: Codable {
    var created: [PlaylistSummary]
    var collected: [PlaylistSummary]
    var more: Bool
    var loading: Bool
    var problem: String
}

struct PeopleState: Codable {
    var items: [UserSummary]
    var more: Bool
    var loading: Bool
    var problem: String
}

struct RecordState: Codable {
    var songs: [Song]
    var counts: [Int]
    var loading: Bool
    var loaded: Bool
    var problem: String
}

struct CheckinMilestone: Codable, Hashable {
    var day: Int
    var claimed: Bool
}

struct CheckinDay: Codable, Hashable {
    var label: String
    var done: Bool
    var today: Bool
}

struct CheckinState: Codable {
    var fetched: Bool
    var loaded: Bool
    var signedToday: Bool
    var streak: Int
    var milestones: [CheckinMilestone]
    var musicLoaded: Bool
    var musicSignedToday: Bool
    var musicText: String
    var musicDays: [CheckinDay]
    var levelLoaded: Bool
    var level: Int
    var progress: Double
    var nowPlay: Int
    var nextPlay: Int
    var nowLogin: Int
    var nextLogin: Int
    var levelFull: Bool
    var signing: Bool
    var musicSigning: Bool
    var auto: Bool
}

struct RegionCity: Codable, Hashable, Identifiable {
    var id: Int
    var name: String
}

struct RegionProvince: Codable, Hashable, Identifiable {
    var id: Int
    var name: String
    var cities: [RegionCity]
}

struct RegionsState: Codable {
    var provinces: [RegionProvince]
    var loading: Bool
}

struct MvState: Codable {
    var id: Int64?
    var loading: Bool
    var loaded: Bool
    var problem: String?
    var name: String?
    var artist: String?
    var artistId: Int64?
    var cover: String?
    var plays: Int64?
    var durationMs: Int64?
    var published: String?
    var description: String?
    var comments: Int?
    var subscribers: Int?
    var subscribed: Bool?
    var resolutions: [Int]?
    var related: [MvSummary]?
    var streaming: Bool?
    var url: String?
    var resolution: Int?
    var streamProblem: String?
}

struct RecognizeMatch: Codable, Hashable {
    var song: Song
    var startMs: Int64
}

struct RecognizerState: Codable {
    var phase: String
    var seconds: Double
    var level: Double
    var matches: [RecognizeMatch]
    var problem: String
}

struct TogetherMember: Codable, Hashable {
    var id: Int64
    var nickname: String
    var avatar: String
}

struct TogetherFriend: Codable, Hashable, Identifiable {
    var user: TogetherMember
    var online: Bool
    var reason: String
    var inviting: Bool
    var invited: Bool
    var id: Int64 { user.id }
}

struct TogetherState: Codable {
    var stage: String
    var host: Bool
    var id: String
    var partner: TogetherMember
    var problem: String
    var linked: Bool
    var active: Bool
    var link: String
    var friends: [TogetherFriend]
    var friendsLoading: Bool
    var friendsLoaded: Bool
    var friendsProblem: String
}

struct ShareContact: Codable, Hashable, Identifiable {
    var id: Int64
    var nickname: String
    var avatar: String
    var recent: Bool
}

struct ShareContacts: Codable {
    var items: [ShareContact]
    var more: Bool
    var loading: Bool
    var loaded: Bool
    var problem: String
}

struct ResolvedLink: Codable, Equatable {
    var pending: Bool
    var kind: String
    var id: Int64
    var serial: Int
    var song: Song?
}

struct CommentFloor: Codable {
    var items: [Comment]
    var total: Int
    var open: Bool
    var more: Bool
    var loading: Bool
    var problem: String
}

struct Emoticon: Codable, Hashable {
    var code: String
    var name: String
}
