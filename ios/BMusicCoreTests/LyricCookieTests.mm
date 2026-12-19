#import <XCTest/XCTest.h>

#import "TestSupport.h"

#include <core/cookie/cookie.hpp>
#include <core/lyric/lyric.hpp>

#include <string>

using namespace b_music_base_ncm;

@interface LyricTests : XCTestCase
@end

@implementation LyricTests

- (void)testParsesTimedLinesInOrder {
    auto lines = lyric::parse_lyric("[00:01.00]第一句\n[00:03.50]第二句\n[00:02.20]中间一句\n");
    std::vector<std::string> texts;
    std::vector<int> times;
    for (const auto& line : lines) {
        if (!line.original_lyric.empty()) {
            texts.push_back(line.original_lyric);
            times.push_back(line.time);
        }
    }
    XCTAssertEqual(texts.size(), 3u);
    XCTAssertEqualStrings(texts[0], "第一句");
    XCTAssertEqualStrings(texts[1], "中间一句");
    XCTAssertEqualStrings(texts[2], "第二句");
    XCTAssertEqual(times[0], 1000);
    XCTAssertEqual(times[1], 2200);
    XCTAssertEqual(times[2], 3500);
}

- (void)testMergesTranslation {
    auto lines = lyric::parse_lyric("[00:01.00]Hello\n[00:04.00]World\n", "[00:01.00]你好\n[00:04.00]世界\n");
    bool sawHello = false;
    for (const auto& line : lines) {
        if (line.original_lyric == "Hello") {
            sawHello = true;
            XCTAssertEqualStrings(line.translated_lyric, "你好");
        }
    }
    XCTAssertTrue(sawHello);
}

- (void)testFindsLineAtTime {
    auto lines = lyric::parse_lyric("[00:01.00]A\n[00:05.00]B\n[00:09.00]C\n");
    const LyricLine* found = lyric::find_lyric_line_at(lines, 6000.0);
    XCTAssertTrue(found != nullptr);
    if (found != nullptr) {
        XCTAssertEqualStrings(found->original_lyric, "B");
    }
}

- (void)testParsesWordTimedLyrics {
    auto lines = lyric::parse_pure_dynamic_lyric("[1000,1500](1000,500,0)你(1500,500,0)好(2000,500,0)呀\n");
    XCTAssertFalse(lines.empty());
    if (!lines.empty()) {
        XCTAssertEqual(lines[0].dynamic_lyric.size(), 3u);
        XCTAssertEqualStrings(lines[0].dynamic_lyric[1].word, "好");
        XCTAssertEqual(lines[0].dynamic_lyric[1].time, 1500);
    }
}

- (void)testSimilarity {
    XCTAssertEqual(lyric::calc_similarity("hello world", "hello world"), 0);
    XCTAssertEqual(lyric::calc_similarity("kitten", "sitting"), 3);
    XCTAssertLessThan(lyric::calc_similarity("hello world", "hello word"),
                      lyric::calc_similarity("hello world", "goodbye moon"));
}

@end

@interface CookieTests : XCTestCase
@end

@implementation CookieTests

- (void)testSessionRoundTrip {
    CookieJar jar;
    jar.set_login_session("TEST_U_VALUE", "TEST_CSRF", "TEST_R_U");
    std::string exported = jar.export_session_json();
    XCTAssertFalse(exported.empty());

    CookieJar restored;
    XCTAssertTrue(restored.import_session_json(exported).has_value());
    XCTAssertEqualStrings(restored.cookie_value("MUSIC_U").value_or(""), "TEST_U_VALUE");
    XCTAssertEqualStrings(restored.cookie_value("__csrf").value_or(""), "TEST_CSRF");
}

- (void)testRejectsMalformedSession {
    CookieJar jar;
    XCTAssertFalse(jar.import_session_json("not json").has_value());
}

- (void)testRoutesByPath {
    CookieJar jar;
    jar.set_login_session("U", "C", "REFRESH");
    std::string refresh = jar.request_cookie_header("https://music.163.com/api/login/token/refresh");
    std::string other = jar.request_cookie_header("https://music.163.com/api/song/detail");
    XCTAssertNotEqual(refresh.find("MUSIC_R_U=REFRESH"), std::string::npos);
    XCTAssertEqual(other.find("MUSIC_R_U=REFRESH"), std::string::npos);
    XCTAssertNotEqual(other.find("MUSIC_U=U"), std::string::npos);
}

@end
