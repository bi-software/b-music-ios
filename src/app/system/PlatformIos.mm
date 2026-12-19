#include "app/system/Platform.h"

#import <CFNetwork/CFNetwork.h>
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

#include <cstdlib>
#include <string>

namespace Platform {

    namespace {
        std::filesystem::path documents() {
            const char* home = std::getenv("HOME");
            return home != nullptr ? std::filesystem::path(home) / "Documents" : std::filesystem::current_path();
        }

        std::string text(NSString* value) {
            return value != nil ? std::string(value.UTF8String) : std::string();
        }

        void openOnMain(NSURL* url) {
            if (url == nil) {
                return;
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
            });
        }
    }

    std::filesystem::path musicFolder() {
        return documents() / "Music";
    }

    std::filesystem::path videosFolder() {
        return documents() / "Videos";
    }

    std::filesystem::path downloadsFolder() {
        return documents() / "Downloads";
    }

    std::vector<std::filesystem::path> musicLibrary() {
        return {musicFolder()};
    }

    std::vector<Drive> fixedDrives() {
        return {};
    }

    std::string systemProxy() {
        std::string server;
        @autoreleasepool {
            CFDictionaryRef settings = CFNetworkCopySystemProxySettings();
            if (settings == nullptr) {
                return server;
            }
            NSDictionary* proxies = (__bridge NSDictionary*) settings;
            NSNumber* enabled = proxies[(NSString*) kCFNetworkProxiesHTTPEnable];
            NSString* host = proxies[(NSString*) kCFNetworkProxiesHTTPProxy];
            NSNumber* port = proxies[(NSString*) kCFNetworkProxiesHTTPPort];
            if (enabled.boolValue && host.length > 0) {
                server = "http://" + text(host);
                if (port != nil && port.intValue > 0) {
                    server += ":" + std::to_string(port.intValue);
                }
            }
            CFRelease(settings);
        }
        return server;
    }

    void reveal(const std::filesystem::path& path) {
        open(path.parent_path());
    }

    void open(const std::filesystem::path& path) {
        @autoreleasepool {
            NSString* folder = [NSString stringWithUTF8String:path.string().c_str()];
            if (folder == nil) {
                return;
            }
            NSURLComponents* shared = [NSURLComponents componentsWithString:@"shareddocuments://"];
            shared.path = folder;
            openOnMain(shared.URL);
        }
    }

    void openUrl(const std::string& url) {
        if (!url.starts_with("https://") && !url.starts_with("http://")) {
            return;
        }
        @autoreleasepool {
            NSString* address = [NSString stringWithUTF8String:url.c_str()];
            openOnMain(address != nil ? [NSURL URLWithString:address] : nil);
        }
    }
}
