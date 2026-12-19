#include "app/player/MediaControlsBackend.h"

#import <Foundation/Foundation.h>
#import <MediaPlayer/MediaPlayer.h>
#include <TargetConditionals.h>
#if TARGET_OS_IPHONE
#import <UIKit/UIKit.h>
#else
#import <AppKit/AppKit.h>
#endif

namespace MediaControls::Backend {

    namespace {
#if TARGET_OS_IPHONE
        using Image = UIImage;
#else
        using Image = NSImage;
#endif

        NSMutableDictionary* info = nil;
        std::uint64_t artSerial = 0;
        bool opened = false;

        NSString* text(const std::string& value) {
            NSString* made = [NSString stringWithUTF8String:value.c_str()];
            return made != nil ? made : @"";
        }

        void publish() {
            [MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo = info.count > 0 ? info : nil;
        }

        void showState(Status status) {
#if TARGET_OS_IPHONE
            (void) status;
#else
            MPNowPlayingPlaybackState state = MPNowPlayingPlaybackStateStopped;
            switch (status) {
                case Status::Playing:
                case Status::Changing: state = MPNowPlayingPlaybackStatePlaying; break;
                case Status::Paused: state = MPNowPlayingPlaybackStatePaused; break;
                default: break;
            }
            [MPNowPlayingInfoCenter defaultCenter].playbackState = state;
#endif
        }

        void listen(MPRemoteCommand* command, Command action) {
            command.enabled = YES;
            [command addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent*) {
                post(action);
                return MPRemoteCommandHandlerStatusSuccess;
            }];
        }

        void fetch(const std::string& url, std::uint64_t serial) {
            std::string secure = url.rfind("http://", 0) == 0 ? "https://" + url.substr(7) : url;
            NSURL* address = [NSURL URLWithString:text(secure)];
            if (address == nil) {
                return;
            }
            NSURLSessionDataTask* task = [[NSURLSession sharedSession]
                      dataTaskWithURL:address
                    completionHandler:^(NSData* data, NSURLResponse*, NSError* error) {
                        if (data == nil || error != nil) {
                            return;
                        }
                        Image* image = [[Image alloc] initWithData:data];
                        if (image == nil) {
                            return;
                        }
                        dispatch_async(dispatch_get_main_queue(), ^{
                            if (opened && serial == artSerial && info.count > 0) {
                                MPMediaItemArtwork* artwork = [[MPMediaItemArtwork alloc]
                                        initWithBoundsSize:image.size
                                            requestHandler:^Image*(CGSize) {
                                                return image;
                                            }];
                                info[MPMediaItemPropertyArtwork] = artwork;
                                [artwork release];
                                publish();
                            }
                            [image release];
                        });
                    }];
            [task resume];
        }
    }

    bool open(void*) {
        @autoreleasepool {
            MPRemoteCommandCenter* center = [MPRemoteCommandCenter sharedCommandCenter];
            listen(center.playCommand, Command::Play);
            listen(center.pauseCommand, Command::Pause);
            listen(center.togglePlayPauseCommand, Command::Toggle);
            listen(center.stopCommand, Command::Stop);
            listen(center.nextTrackCommand, Command::Next);
            listen(center.previousTrackCommand, Command::Previous);
            center.changePlaybackPositionCommand.enabled = YES;
            [center.changePlaybackPositionCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(
                                                          MPRemoteCommandEvent* event) {
                MPChangePlaybackPositionCommandEvent* change = (MPChangePlaybackPositionCommandEvent*) event;
                post(Command::Seek, change.positionTime);
                return MPRemoteCommandHandlerStatusSuccess;
            }];
            info = [[NSMutableDictionary alloc] init];
            opened = true;
        }
        return true;
    }

    void track(const Track& track) {
        if (!opened) {
            return;
        }
        @autoreleasepool {
            artSerial++;
            [info removeAllObjects];
            if (track.id == 0 && track.title.empty()) {
                publish();
                showState(Status::Stopped);
                return;
            }
            info[MPMediaItemPropertyTitle] = text(track.title);
            info[MPMediaItemPropertyArtist] = text(track.artist);
            info[MPMediaItemPropertyAlbumTitle] = text(track.album);
            info[MPMediaItemPropertyPlaybackDuration] = @(track.duration);
            info[MPNowPlayingInfoPropertyMediaType] = @(MPNowPlayingInfoMediaTypeAudio);
            publish();
            if (!track.cover.empty()) {
                fetch(track.cover, artSerial);
            }
        }
    }

    void timeline(const Timeline& timeline, bool) {
        if (!opened) {
            return;
        }
        @autoreleasepool {
            if (info.count > 0) {
                info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = @(timeline.position);
                if (timeline.duration > 0.0) {
                    info[MPMediaItemPropertyPlaybackDuration] = @(timeline.duration);
                }
                info[MPNowPlayingInfoPropertyPlaybackRate] = @(timeline.status == Status::Playing ? timeline.rate : 0.0);
                info[MPNowPlayingInfoPropertyDefaultPlaybackRate] = @1.0;
                publish();
            }
            showState(timeline.status);
        }
    }

    void pump() {
    }

    void close() {
        if (!opened) {
            return;
        }
        @autoreleasepool {
            MPRemoteCommandCenter* center = [MPRemoteCommandCenter sharedCommandCenter];
            for (MPRemoteCommand* command in @[ center.playCommand, center.pauseCommand, center.togglePlayPauseCommand,
                                                center.stopCommand, center.nextTrackCommand,
                                                center.previousTrackCommand, center.changePlaybackPositionCommand ]) {
                [command removeTarget:nil];
            }
            [MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo = nil;
            showState(Status::Stopped);
            [info release];
            info = nil;
            opened = false;
            artSerial++;
        }
    }
}
