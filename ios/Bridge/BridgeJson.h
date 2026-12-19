#pragma once

#import <Foundation/Foundation.h>

#include "app/music/Comments.h"
#include "app/music/Library.h"
#include "app/music/Lyrics.h"
#include "app/music/MusicSearch.h"
#include "app/music/SongJson.h"

#include <nlohmann/json.hpp>

#include <cstdint>
#include <string>
#include <vector>

namespace BridgeJson {
    using nlohmann::json;

    inline std::string text(NSString* value) {
        return value != nil ? std::string(value.UTF8String) : std::string();
    }

    inline NSData* data(const json& doc) {
        std::string out = doc.dump(-1, ' ', false, json::error_handler_t::replace);
        return [NSData dataWithBytes:out.data() length:out.size()];
    }

    inline json songs(const std::vector<MusicSearch::Song>& list) {
        json out = json::array();
        for (const MusicSearch::Song& song : list) {
            out.push_back(SongJson::write(song));
        }
        return out;
    }

    inline std::vector<MusicSearch::Song> songsFrom(NSData* raw) {
        std::vector<MusicSearch::Song> out;
        if (raw == nil) {
            return out;
        }
        json doc = json::parse((const char*) raw.bytes, (const char*) raw.bytes + raw.length, nullptr, false);
        if (!doc.is_array()) {
            return out;
        }
        for (const json& item : doc) {
            MusicSearch::Song song = SongJson::read(item);
            if (song.id != 0 || !song.file.empty()) {
                out.push_back(std::move(song));
            }
        }
        return out;
    }

    inline std::vector<std::int64_t> idsFrom(NSArray<NSNumber*>* values) {
        std::vector<std::int64_t> out;
        for (NSNumber* value in values) {
            out.push_back(value.longLongValue);
        }
        return out;
    }

    inline json playlist(const MusicSearch::Playlist& item) {
        return {{"id", item.id},           {"name", item.name},     {"cover", item.cover},
                {"creator", item.creator}, {"creatorId", item.creatorId}, {"tracks", item.tracks},
                {"plays", item.plays}};
    }

    inline json playlists(const std::vector<MusicSearch::Playlist>& list) {
        json out = json::array();
        for (const MusicSearch::Playlist& item : list) {
            out.push_back(playlist(item));
        }
        return out;
    }

    inline json album(const MusicSearch::Album& item) {
        return {{"id", item.id},         {"name", item.name},     {"artists", item.artists},
                {"cover", item.cover},   {"tracks", item.tracks}, {"published", item.published}};
    }

    inline json albums(const std::vector<MusicSearch::Album>& list) {
        json out = json::array();
        for (const MusicSearch::Album& item : list) {
            out.push_back(album(item));
        }
        return out;
    }

    inline json artists(const std::vector<MusicSearch::Artist>& list) {
        json out = json::array();
        for (const MusicSearch::Artist& item : list) {
            out.push_back({{"id", item.id},
                           {"name", item.name},
                           {"avatar", item.avatar},
                           {"alias", item.alias},
                           {"songs", item.songs},
                           {"albums", item.albums}});
        }
        return out;
    }

    inline json users(const std::vector<MusicSearch::User>& list) {
        json out = json::array();
        for (const MusicSearch::User& item : list) {
            out.push_back({{"id", item.id},
                           {"nickname", item.nickname},
                           {"avatar", item.avatar},
                           {"signature", item.signature}});
        }
        return out;
    }

    inline json shelfPlaylists(const std::vector<Library::Playlist>& list) {
        json out = json::array();
        for (const Library::Playlist& item : list) {
            out.push_back({{"id", item.id}, {"name", item.name}, {"cover", item.cover}});
        }
        return out;
    }

    inline json words(const std::vector<Lyrics::Word>& list) {
        json out = json::array();
        for (const Lyrics::Word& word : list) {
            out.push_back({{"start", word.start}, {"duration", word.duration}, {"text", word.text}});
        }
        return out;
    }

    inline json comment(const Comments::Comment& item) {
        return {{"id", item.id},
                {"userId", item.userId},
                {"nickname", item.nickname},
                {"avatar", item.avatar},
                {"content", item.content},
                {"when", item.when},
                {"time", item.time},
                {"location", item.location},
                {"likes", item.likes},
                {"liked", item.liked},
                {"replies", item.replies},
                {"replyTo", item.replyTo},
                {"target", item.target}};
    }

    inline json mvs(const std::vector<MusicSearch::Mv>& list) {
        json out = json::array();
        for (const MusicSearch::Mv& item : list) {
            out.push_back({{"id", item.id},
                           {"name", item.name},
                           {"artist", item.artist},
                           {"artistId", item.artistId},
                           {"cover", item.cover},
                           {"plays", item.plays},
                           {"durationMs", item.durationMs},
                           {"published", item.published}});
        }
        return out;
    }

    inline json podcasts(const std::vector<MusicSearch::Podcast>& list) {
        json out = json::array();
        for (const MusicSearch::Podcast& item : list) {
            out.push_back({{"id", item.id},
                           {"name", item.name},
                           {"cover", item.cover},
                           {"host", item.host},
                           {"description", item.description},
                           {"programs", item.programs},
                           {"subscribers", item.subscribers}});
        }
        return out;
    }

    inline json voices(const std::vector<MusicSearch::Voice>& list) {
        json out = json::array();
        for (const MusicSearch::Voice& item : list) {
            out.push_back({{"id", item.id},
                           {"name", item.name},
                           {"cover", item.cover},
                           {"host", item.host},
                           {"durationMs", item.durationMs}});
        }
        return out;
    }

    inline json strings(NSArray<NSString*>* values) {
        json out = json::array();
        for (NSString* value in values) {
            out.push_back(std::string(value.UTF8String));
        }
        return out;
    }
}
