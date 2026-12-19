import XCTest
@testable import BMusic

@MainActor
final class SnapshotDecodingTests: XCTestCase {
    private func decode<T: Decodable>(_ type: T.Type, _ data: Data, file: StaticString = #filePath, line: UInt = #line) {
        do {
            _ = try JSONDecoder().decode(type, from: data)
        } catch {
            XCTFail("\(type) failed to decode: \(error)\n\(String(decoding: data, as: UTF8.self).prefix(400))",
                    file: file, line: line)
        }
    }

    func testLiveSnapshotsDecode() {
        XCTAssertTrue(BMKit.started())
        decode(AccountState.self, BMKit.account())
        decode(LoginState.self, BMKit.login())
        decode(PlayerState.self, BMKit.player())
        decode([Song].self, BMKit.queue())
        decode(SettingsState.self, BMKit.settings())
        decode(LibraryState.self, BMKit.library())
        decode(LyricsState.self, BMKit.lyrics())
        decode(HomeState.self, BMKit.home())
        decode(DailyState.self, BMKit.daily())
        decode(RadarState.self, BMKit.radar())
        decode(ChartsState.self, BMKit.charts())
        decode(PlazaState.self, BMKit.plaza("全部"))
        decode(LatestAlbumsState.self, BMKit.latestAlbums("ALL"))
        decode(SearchHot.self, BMKit.searchHot())
        decode(SearchSuggest.self, BMKit.searchSuggest())
        decode(SearchListing.self, BMKit.searchListing(.songs))
        decode(PlaylistDetail.self, BMKit.playlist(3778678))
        decode(AlbumDetail.self, BMKit.album(32311))
        decode(ArtistDetail.self, BMKit.artist(6452))
        decode(ArtistAlbums.self, BMKit.artistAlbums(6452))
        decode(CommentThread.self, BMKit.comments(.song, target: 186016))
        decode(RecentState.self, BMKit.recent())
        decode(SongInfoState.self, BMKit.songInfo(186016))
    }

    func testSongRoundTripsThroughTheBridge() throws {
        let song = Song(id: 0, name: "离线歌曲", artists: "某歌手", artistIds: [], artistNames: ["某歌手"],
                        translation: "", album: "", albumId: 0, mvId: 0, cover: "", durationMs: 1000, vip: false,
                        file: "/nonexistent/song.flac")
        let data = try JSONEncoder().encode([song])
        let back = try JSONDecoder().decode([Song].self, from: data)
        XCTAssertEqual(back, [song])
        XCTAssertEqual(song.subtitle, "某歌手")
    }
}

final class HelperTests: XCTestCase {
    func testDurations() {
        XCTAssertEqual(Format.duration(seconds: 0), "0:00")
        XCTAssertEqual(Format.duration(seconds: .nan), "0:00")
        XCTAssertEqual(Format.duration(seconds: 59.9), "0:59")
        XCTAssertEqual(Format.duration(seconds: 61), "1:01")
        XCTAssertEqual(Format.duration(seconds: 3725), "1:02:05")
        XCTAssertEqual(Format.duration(milliseconds: 245_000), "4:05")
    }

    func testCounts() {
        XCTAssertEqual(Format.count(9999), "9999")
        XCTAssertEqual(Format.count(10_000), "1万")
        XCTAssertEqual(Format.count(123_456), "12.3万")
        XCTAssertEqual(Format.count(340_000_000), "3.4亿")
    }

    func testCoverUrls() {
        XCTAssertNil(Covers.url("", size: 100))
        XCTAssertNil(Covers.url("file:///etc/passwd", size: 100))
        XCTAssertEqual(Covers.url("http://p1.music.126.net/a.jpg", size: 200)?.absoluteString,
                       "https://p1.music.126.net/a.jpg?param=200y200")
        XCTAssertEqual(Covers.url("https://p1.music.126.net/a.jpg?x=1", size: 200)?.absoluteString,
                       "https://p1.music.126.net/a.jpg?x=1")
        XCTAssertEqual(Covers.url("https://p1.music.126.net/a.jpg", size: 0)?.absoluteString,
                       "https://p1.music.126.net/a.jpg")
    }

    func testMembershipLabel() throws {
        let json = #"{"signedIn":true,"restoring":false,"userId":1,"nickname":"n","avatar":"","detail":"","membership":"svip","vipLevel":7,"membershipExpire":0}"#
        let account = try JSONDecoder().decode(AccountState.self, from: Data(json.utf8))
        XCTAssertEqual(account.membershipLabel, "SVIP")
    }

    func testPlayModes() {
        XCTAssertEqual(PlayMode(rawValue: 3), .shuffle)
        XCTAssertEqual(PlayMode.cycle.count, 4)
        XCTAssertFalse(PlayMode.cycle.contains(.roam))
        for mode in PlayMode.allCases {
            XCTAssertFalse(mode.title.isEmpty)
            XCTAssertNotNil(UIImage(systemName: mode.symbol), "missing SF Symbol \(mode.symbol)")
        }
    }

    private func lyrics(_ starts: [Int], synced: Bool = true) -> LyricsState {
        LyricsState(state: "ready", song: 1, synced: synced, dynamic: false, translated: false, revision: 1,
                    lines: starts.map {
                        LyricLine(start: $0, duration: 1000, text: "line \($0)", translation: "", roman: "",
                                  interlude: false, credit: false, duet: false, background: "", words: [])
                    })
    }

    func testLyricLineLookup() {
        let state = lyrics([1000, 2000, 2000, 5000])
        XCTAssertNil(state.lineIndex(at: 999))
        XCTAssertEqual(state.lineIndex(at: 1000), 0)
        XCTAssertEqual(state.lineIndex(at: 1999), 0)
        XCTAssertEqual(state.lineIndex(at: 2000), 2)
        XCTAssertEqual(state.lineIndex(at: 4999), 2)
        XCTAssertEqual(state.lineIndex(at: 60_000), 3)
        XCTAssertNil(lyrics([]).lineIndex(at: 10))
        XCTAssertNil(lyrics([0, 10], synced: false).lineIndex(at: 5))
    }
}
