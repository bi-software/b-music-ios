#import "BMKit.h"

#include "BridgeHooks.h"
#include "BridgeJson.h"
#include "EmbeddedAssets.h"

#include "app/player/AudioPitch.h"
#include "app/player/AudioPulse.h"
#include "app/system/Config.h"
#include "app/system/Json.h"
#include "app/system/Notices.h"

#include <cmath>
#include <deque>
#include <string>

using nlohmann::json;
using namespace BridgeJson;

namespace {
    struct Toast {
        Notices::Kind kind;
        std::string text;
    };

    std::deque<Toast> toasts;
    int liveSerial = 0;

    void push(Notices::Kind kind, const std::string& value) {
        if (value.empty()) {
            return;
        }
        toasts.push_back({kind, value});
        while (toasts.size() > 8) {
            toasts.pop_front();
        }
    }

    const char* kindName(Notices::Kind kind) {
        switch (kind) {
            case Notices::Kind::Done: return "done";
            case Notices::Kind::Failed: return "failed";
            default: return "info";
        }
    }

    json theme(const char* id, const unsigned char* bytes, unsigned int size) {
        json doc = json::parse(bytes, bytes + size, nullptr, false);
        if (!doc.is_object()) {
            return json(nullptr);
        }
        return {{"id", id},
                {"name", Json::text(doc, "name", id)},
                {"base", Json::text(doc, "base", "dark")},
                {"colors", doc.contains("colors") && doc["colors"].is_object() ? doc["colors"] : json::object()}};
    }
}

void bridgeInstallNotices() {
    Notices::Display display;
    display.add = [](Notices::Kind kind, const std::string& value, long long) { push(kind, value); };
    display.live = [](Notices::Kind kind, const std::string& value) {
        push(kind, value);
        return "live-" + std::to_string(++liveSerial);
    };
    display.finish = [](const std::string&, Notices::Kind kind, const std::string& value, long long) {
        push(kind, value);
    };
    display.offer = [](Notices::Kind kind, const std::string& value, const std::string&, const std::string&,
                       std::function<void()>, long long) { push(kind, value); };
    Notices::show(std::move(display));
}

@implementation BMKit (Appearance)

+ (NSData*)iconFont {
    return [NSData dataWithBytes:EmbeddedAssets::iconFont length:EmbeddedAssets::iconFontSize];
}

+ (NSData*)themes {
    json out = json::array();
    out.push_back(theme("plain", EmbeddedAssets::themePlain, EmbeddedAssets::themePlainSize));
    out.push_back(theme("dark", EmbeddedAssets::themeDark, EmbeddedAssets::themeDarkSize));
    out.push_back(theme("light", EmbeddedAssets::themeLight, EmbeddedAssets::themeLightSize));
    out.push_back(theme("iridium-dark", EmbeddedAssets::themeIridiumDark, EmbeddedAssets::themeIridiumDarkSize));
    out.push_back(theme("iridium-light", EmbeddedAssets::themeIridiumLight, EmbeddedAssets::themeIridiumLightSize));
    return data(out);
}

+ (NSString*)theme {
    return [NSString stringWithUTF8String:Json::text(Config::data(), "theme", "plain").c_str()];
}

+ (void)setTheme:(NSString*)value {
    Config::data()["theme"] = text(value);
    Config::save();
}

+ (NSString*)accent {
    return [NSString stringWithUTF8String:Json::text(Config::data(), "accent", "#4F7DFF").c_str()];
}

+ (void)setAccent:(NSString*)hex {
    Config::data()["accent"] = text(hex);
    Config::save();
}

+ (BOOL)flag:(NSString*)key fallback:(BOOL)fallback {
    return Json::boolean(Config::data(), text(key).c_str(), fallback);
}

+ (void)setFlag:(NSString*)key on:(BOOL)on {
    Config::data()[text(key)] = (bool) on;
    Config::save();
}

+ (NSString*)text:(NSString*)key fallback:(NSString*)fallback {
    return [NSString stringWithUTF8String:Json::text(Config::data(), text(key).c_str(), text(fallback)).c_str()];
}

+ (void)setText:(NSString*)key value:(NSString*)value {
    Config::data()[text(key)] = text(value);
    Config::save();
}

+ (NSData*)takeNotices {
    json out = json::array();
    for (const Toast& toast : toasts) {
        out.push_back({{"kind", kindName(toast.kind)}, {"text", toast.text}});
    }
    toasts.clear();
    return data(out);
}

@end

@implementation BMKit (Motion)

+ (NSArray<NSNumber*>*)pulse {
    AudioPulse::Frame frame = AudioPulse::read();
    NSMutableArray<NSNumber*>* out = [NSMutableArray arrayWithCapacity:AudioPulse::BANDS + 4];
    [out addObject:@(frame.level)];
    for (int i = 0; i < AudioPulse::BANDS; i++) {
        [out addObject:@(frame.bands[i])];
    }
    [out addObject:@(frame.strength)];
    [out addObject:@(frame.beats)];
    [out addObject:@(frame.tempo)];
    return out;
}

+ (double)pitchFrom:(double)from to:(double)to {
    float note = 0.0f;
    return AudioPitch::measure(from, to, note) ? (double) note : NAN;
}

+ (double)pitchReach {
    return AudioPitch::reach();
}

+ (NSString*)lyricMode {
    const nlohmann::json& doc = Config::data();
    if (doc.is_object()) {
        auto found = doc.find("lyricMode");
        if (found != doc.end() && found->is_string() && found->get<std::string>() == "motion") {
            return @"motion";
        }
    }
    return @"scroll";
}

+ (void)setLyricMode:(NSString*)mode {
    Config::data()["lyricMode"] = [mode isEqualToString:@"motion"] ? "motion" : "scroll";
    Config::save();
}

@end
