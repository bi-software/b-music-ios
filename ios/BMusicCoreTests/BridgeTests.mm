#import <AVFoundation/AVFoundation.h>
#import <XCTest/XCTest.h>

#import "BMKit.h"

#include <cmath>

@interface BridgeTests : XCTestCase
@end

@implementation BridgeTests

+ (void)setUp {
    [super setUp];
    [BMKit start];
}

- (id)json:(NSData*)data {
    NSError* error = nil;
    id value = [NSJSONSerialization JSONObjectWithData:data options:0 error:&error];
    XCTAssertNil(error);
    return value;
}

- (void)pumpFor:(NSTimeInterval)seconds until:(BOOL (^)(void))done {
    NSDate* deadline = [NSDate dateWithTimeIntervalSinceNow:seconds];
    while ([deadline timeIntervalSinceNow] > 0) {
        [BMKit poll];
        if (done != nil && done()) {
            return;
        }
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.02]];
    }
}

- (void)testStarted {
    XCTAssertTrue([BMKit started]);
    XCTAssertGreaterThan([BMKit version].length, 0u);
    XCTAssertTrue([[BMKit dataDirectory] containsString:@"Library/Application Support/b-music"]);
}

- (void)testCaBundleInstalled {
    const char* path = getenv("CURL_CA_BUNDLE");
    XCTAssertTrue(path != nullptr);
    NSString* pem = [NSString stringWithContentsOfFile:@(path) encoding:NSUTF8StringEncoding error:nil];
    XCTAssertTrue([pem containsString:@"-----BEGIN CERTIFICATE-----"]);
}

- (void)testSignedOutSnapshots {
    NSDictionary* account = [self json:[BMKit account]];
    XCTAssertEqualObjects(account[@"signedIn"], @NO);
    for (NSString* key in @[ @"restoring", @"userId", @"nickname", @"avatar", @"membership", @"vipLevel" ]) {
        XCTAssertNotNil(account[key], @"account.%@", key);
    }
    NSDictionary* login = [self json:[BMKit login]];
    XCTAssertEqualObjects(login[@"busy"], @NO);
    XCTAssertEqualObjects(login[@"problem"], @"");
    NSDictionary* library = [self json:[BMKit library]];
    XCTAssertTrue([library[@"created"] isKindOfClass:[NSArray class]]);
}

- (void)testSettingsRoundTrip {
    NSDictionary* before = [self json:[BMKit settings]];
    BOOL fade = [before[@"fade"] boolValue];
    [BMKit setFade:!fade];
    NSDictionary* after = [self json:[BMKit settings]];
    XCTAssertEqual([after[@"fade"] boolValue], !fade);
    [BMKit setFade:fade];
    [BMKit setLyricScript:2];
    XCTAssertEqualObjects([self json:[BMKit settings]][@"lyricScript"], @2);
    [BMKit setLyricScript:0];
}

- (void)testPlayerSnapshotShape {
    NSDictionary* player = [self json:[BMKit player]];
    for (NSString* key in @[ @"state", @"waiting", @"index", @"count", @"mode", @"quality", @"qualities", @"level",
                             @"liked", @"volume", @"speed" ]) {
        XCTAssertNotNil(player[key], @"player.%@", key);
    }
    XCTAssertEqual([player[@"qualities"] count], 8u);
    XCTAssertTrue([[self json:[BMKit queue]] isKindOfClass:[NSArray class]]);
    NSDictionary* lyrics = [self json:[BMKit lyrics]];
    XCTAssertTrue([lyrics[@"lines"] isKindOfClass:[NSArray class]]);
}

- (void)testIgnoresBadSongLists {
    NSUInteger before = [[self json:[BMKit queue]] count];
    [BMKit play:[@"not json" dataUsingEncoding:NSUTF8StringEncoding] index:0];
    [BMKit play:[@"[{\"name\":\"no id and no file\"}]" dataUsingEncoding:NSUTF8StringEncoding] index:3];
    [BMKit jump:9999];
    [BMKit removeFromQueue:-1];
    XCTAssertEqual([[self json:[BMKit queue]] count], before);
}

- (NSString*)makeTone:(double)seconds {
    double rate = 44100;
    AVAudioFormat* format = [[AVAudioFormat alloc] initStandardFormatWithSampleRate:rate channels:2];
    AVAudioFrameCount frames = (AVAudioFrameCount) (rate * seconds);
    AVAudioPCMBuffer* buffer = [[AVAudioPCMBuffer alloc] initWithPCMFormat:format frameCapacity:frames];
    buffer.frameLength = frames;
    for (AVAudioFrameCount i = 0; i < frames; i++) {
        float sample = 0.2f * (float) sin(2.0 * M_PI * 440.0 * i / rate);
        buffer.floatChannelData[0][i] = sample;
        buffer.floatChannelData[1][i] = sample;
    }
    NSArray* attempts = @[ @[ @"m4a", @(kAudioFormatMPEG4AAC) ], @[ @"flac", @(kAudioFormatFLAC) ] ];
    for (NSArray* attempt in attempts) {
        NSString* path = [NSTemporaryDirectory() stringByAppendingPathComponent:
                                                         [NSString stringWithFormat:@"tone.%@", attempt[0]]];
        [[NSFileManager defaultManager] removeItemAtPath:path error:nil];
        NSDictionary* settings = @{
            AVFormatIDKey : attempt[1],
            AVSampleRateKey : @(rate),
            AVNumberOfChannelsKey : @2,
        };
        NSError* error = nil;
        AVAudioFile* file = [[AVAudioFile alloc] initForWriting:[NSURL fileURLWithPath:path]
                                                       settings:settings
                                                   commonFormat:AVAudioPCMFormatFloat32
                                                    interleaved:NO
                                                          error:&error];
        if (file != nil && [file writeFromBuffer:buffer error:&error]) {
            file = nil;
            return path;
        }
    }
    return nil;
}

- (void)testPlaysLocalFileThroughTheRealPipeline {
    NSString* path = [self makeTone:6.0];
    XCTAssertNotNil(path, @"could not encode a test tone");
    if (path == nil) {
        return;
    }
    NSDictionary* song = @{ @"id" : @0, @"name" : @"Test Tone", @"artists" : @"B Music", @"file" : path,
                            @"durationMs" : @6000 };
    [BMKit play:[NSJSONSerialization dataWithJSONObject:@[ song ] options:0 error:nil] index:0];

    [self pumpFor:10 until:^BOOL {
        return [BMKit playing] && [BMKit position] > 0.5;
    }];
    NSDictionary* player = [self json:[BMKit player]];
    XCTAssertEqualObjects(player[@"state"], @"playing");
    XCTAssertEqualObjects(player[@"song"][@"name"], @"Test Tone");
    XCTAssertGreaterThan([BMKit position], 0.5);
    XCTAssertEqualWithAccuracy([BMKit duration], 6.0, 0.3);

    [BMKit seek:4.0];
    [self pumpFor:3 until:^BOOL {
        return [BMKit position] >= 3.9;
    }];
    XCTAssertGreaterThanOrEqual([BMKit position], 3.9);

    [BMKit pause];
    [self pumpFor:2 until:^BOOL {
        return ![BMKit playing];
    }];
    XCTAssertEqualObjects([self json:[BMKit player]][@"state"], @"paused");
    double held = [BMKit position];
    [self pumpFor:0.6 until:nil];
    XCTAssertEqualWithAccuracy([BMKit position], held, 0.05, @"position moved while paused");

    [BMKit clearQueue];
    [self pumpFor:1 until:^BOOL {
        return [[self json:[BMKit queue]] count] == 0;
    }];
    XCTAssertEqual([[self json:[BMKit queue]] count], 0u);
}

@end
