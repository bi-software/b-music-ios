import Foundation
import Observation

enum Route: Hashable {
    case playlist(Int64)
    case album(Int64)
    case artist(Int64)
    case daily
    case radar
    case recent
    case comments(CommentTarget)
    case settings
    case podcast(Int64)
    case podcasts
    case podcastCategory(Int64, String)
    case myPodcasts
    case follow
    case collection
    case cloud
    case downloads
    case local
    case messages
    case thread(MessagePeer)
    case user(Int64)
    case people(Int64, follows: Bool)
    case record(Int64)
    case account
    case song(Song)
    case mv(Int64)

    var ownsBottom: Bool {
        if case .thread = self {
            return true
        }
        return false
    }
}

struct CommentTarget: Hashable {
    var kind: BMCommentKind
    var id: Int64
    var title: String
}

struct MessagePeer: Hashable {
    var id: Int64
    var nickname: String
    var avatar: String
}

enum Place: Hashable {
    case recommend
    case featured
    case podcast
    case follow
    case search
    case mine
    case liked
    case downloads
    case recent
    case collection
    case myPodcasts
    case local
    case cloud
    case messages
    case playlist(Int64)

    static let tabs: [Place] = [.recommend, .search, .featured, .mine]
    static let discover: [Place] = [.recommend, .featured, .podcast, .follow]
    static let library: [Place] = [.liked, .downloads, .recent, .collection, .myPodcasts, .local, .cloud]

    var title: String {
        switch self {
        case .recommend: return "推荐"
        case .featured: return "精选"
        case .podcast: return "播客"
        case .follow: return "关注"
        case .search: return "搜索"
        case .mine: return "我的"
        case .liked: return "我喜欢的音乐"
        case .downloads: return "下载管理"
        case .recent: return "最近播放"
        case .collection: return "我的收藏"
        case .myPodcasts: return "我的播客"
        case .local: return "本地音乐"
        case .cloud: return "音乐网盘"
        case .messages: return "消息"
        case .playlist: return "歌单"
        }
    }

    var icon: Lucide {
        switch self {
        case .recommend: return .home
        case .featured: return .compass
        case .podcast: return .podcast
        case .follow: return .users
        case .search: return .search
        case .mine: return .user
        case .liked: return .heart
        case .downloads: return .download
        case .recent: return .history
        case .collection: return .bookmark
        case .myPodcasts: return .mic
        case .local: return .folderOpen
        case .cloud: return .cloud
        case .messages: return .message
        case .playlist: return .music
        }
    }

    var needsAccount: Bool {
        switch self {
        case .recommend, .featured, .podcast, .search, .mine, .local, .downloads, .playlist: return false
        default: return true
        }
    }

    var identifier: String {
        switch self {
        case .recommend: return "recommend"
        case .featured: return "featured"
        case .podcast: return "podcast"
        case .follow: return "follow"
        case .search: return "search"
        case .mine: return "mine"
        case .liked: return "liked"
        case .downloads: return "downloads"
        case .recent: return "recent"
        case .collection: return "collection"
        case .myPodcasts: return "myPodcasts"
        case .local: return "local"
        case .cloud: return "cloud"
        case .messages: return "messages"
        case .playlist(let id): return "playlist.\(id)"
        }
    }

    static let all: [Place] = tabs + [.podcast, .follow] + library + [.messages]

    var tabTitle: String {
        self == .recommend ? "首页" : title
    }
}

@MainActor
@Observable
final class Router {
    var place: Place = .recommend
    var paths: [Place: [Route]] = [:]

    func path(for place: Place) -> [Route] {
        paths[place] ?? []
    }

    func setPath(_ path: [Route], for place: Place) {
        paths[place] = path
    }

    @ObservationIgnored var willOpen: (() -> Void)?

    func open(_ route: Route) {
        willOpen?()
        paths[place, default: []].append(route)
    }

    func popToRoot() {
        paths[place] = []
    }
}
