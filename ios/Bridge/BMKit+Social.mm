#import "BMKit.h"

#include "BridgeHooks.h"
#include "BridgeJson.h"

#include "app/music/Account.h"
#include "app/music/Checkin.h"
#include "app/music/Comments.h"
#include "app/music/Events.h"
#include "app/music/Links.h"
#include "app/music/Messages.h"
#include "app/music/MusicApi.h"
#include "app/music/Profile.h"
#include "app/music/Recognizer.h"
#include "app/music/Share.h"
#include "app/music/Together.h"
#include "app/music/Users.h"
#include "app/system/Notices.h"

#include <algorithm>
#include <map>
#include <string>
#include <vector>

using nlohmann::json;
using namespace BridgeJson;

namespace {
    std::int64_t viewingMessages = -1;

    Comments::Kind commentKind(BMCommentKind kind) {
        switch (kind) {
            case BMCommentKindPlaylist: return Comments::Kind::Playlist;
            case BMCommentKindAlbum: return Comments::Kind::Album;
            case BMCommentKindEvent: return Comments::Kind::Event;
            case BMCommentKindMv: return Comments::Kind::Mv;
            default: return Comments::Kind::Song;
        }
    }

    Messages::Box box(NSInteger value) {
        switch (value) {
            case 1: return Messages::Box::Mentions;
            case 2: return Messages::Box::Notices;
            default: return Messages::Box::Comments;
        }
    }

    const char* targetName(Messages::Target target) {
        switch (target) {
            case Messages::Target::Song: return "song";
            case Messages::Target::Playlist: return "playlist";
            case Messages::Target::Album: return "album";
            case Messages::Target::Mv: return "mv";
            case Messages::Target::Event: return "event";
            case Messages::Target::Program: return "program";
            case Messages::Target::Radio: return "radio";
            case Messages::Target::User: return "user";
            default: return "";
        }
    }

    const char* linkKind(Links::Kind kind) {
        switch (kind) {
            case Links::Kind::Song: return "song";
            case Links::Kind::Playlist: return "playlist";
            case Links::Kind::Album: return "album";
            case Links::Kind::Artist: return "artist";
            case Links::Kind::User: return "user";
            case Links::Kind::Mv: return "mv";
            default: return "";
        }
    }

    json people(const Users::People& state) {
        return {{"items", users(state.items)},
                {"more", state.more},
                {"loading", state.loading},
                {"problem", state.problem}};
    }

    json content(const Messages::Content& item) {
        return {{"type", item.type},
                {"text", item.text},
                {"title", item.title},
                {"kind", item.kind},
                {"resource", item.resource},
                {"name", item.name},
                {"detail", item.detail},
                {"cover", item.cover},
                {"link", item.link},
                {"web", item.web},
                {"preview", Messages::preview(item)}};
    }

    struct Mv {
        bool loading = false;
        bool loaded = false;
        std::string problem;
        b_music_base_ncm::MvBrief info;
        std::string desc;
        int comments = 0;
        int subscribers = 0;
        bool subscribed = false;
        std::vector<int> resolutions;
        std::vector<MusicSearch::Mv> related;
        bool streaming = false;
        std::string url;
        int resolution = 0;
        std::string streamProblem;
        int ticket = 0;
    };

    std::map<std::int64_t, Mv> mvStates;

    struct Link {
        bool pending = false;
        std::string kind;
        std::int64_t id = 0;
        int serial = 0;
        json song;
    } resolved;

    void settle(int serial, Links::Target target) {
        resolved.kind = linkKind(target.kind);
        resolved.id = target.id;
        resolved.song = nullptr;
        if (target.kind != Links::Kind::Song) {
            resolved.pending = false;
            return;
        }
        resolved.pending = true;
        std::int64_t id = target.id;
        MusicApi::request<b_music_base_ncm::MusicDetail>(
                [id](MusicApi::Client& client) { return client.get_song_detail(id); },
                [serial](MusicApi::Result<b_music_base_ncm::MusicDetail> result) {
                    if (serial != resolved.serial) {
                        return;
                    }
                    resolved.pending = false;
                    if (result && result->song_id > 0) {
                        resolved.song = SongJson::write(MusicSearch::songFrom(*result));
                    } else {
                        resolved.kind.clear();
                        resolved.id = 0;
                    }
                });
    }

    const char* recognizerPhase(Recognizer::Phase phase) {
        switch (phase) {
            case Recognizer::Phase::Listening: return "listening";
            case Recognizer::Phase::Found: return "found";
            case Recognizer::Phase::Missed: return "missed";
            case Recognizer::Phase::Silent: return "silent";
            case Recognizer::Phase::Failed: return "failed";
            default: return "idle";
        }
    }

    const char* togetherStage(Together::Stage stage) {
        switch (stage) {
            case Together::Stage::Starting: return "starting";
            case Together::Stage::Joining: return "joining";
            case Together::Stage::Waiting: return "waiting";
            case Together::Stage::Live: return "live";
            default: return "idle";
        }
    }

    json member(const Together::Member& item) {
        return {{"id", item.id}, {"nickname", item.nickname}, {"avatar", item.avatar}};
    }

    void stream(std::int64_t id, int resolution) {
        Mv& state = mvStates[id];
        int serial = ++state.ticket;
        state.streaming = true;
        state.streamProblem.clear();
        MusicApi::request<b_music_base_ncm::MvPlayUrl>(
                [id, resolution](MusicApi::Client& client) { return client.get_mv_play_url(id, resolution); },
                [id, serial](MusicApi::Result<b_music_base_ncm::MvPlayUrl> result) {
                    Mv& state = mvStates[id];
                    if (serial != state.ticket) {
                        return;
                    }
                    state.streaming = false;
                    if (!result || result->url.empty()) {
                        state.streamProblem = "视频地址获取失败";
                        return;
                    }
                    state.url = result->url;
                    state.resolution = result->resolution;
                });
    }
}

void bridgeTick() {
    Messages::tick(viewingMessages >= 0, std::max<std::int64_t>(viewingMessages, 0));
    Together::tick();
    Checkin::poll();
}

@implementation BMKit (Social)

#pragma mark Follow feed

+ (NSData*)events {
    const Events::Feed& feed = Events::feed();
    json items = json::array();
    for (const Events::Item& item : feed.items) {
        json pictures = json::array();
        for (const Events::Picture& picture : item.pictures) {
            pictures.push_back({{"url", picture.url},
                                {"square", picture.square},
                                {"width", picture.width},
                                {"height", picture.height}});
        }
        items.push_back({{"id", item.id},
                         {"type", item.type},
                         {"time", item.time},
                         {"userId", item.userId},
                         {"nickname", item.nickname},
                         {"avatar", item.avatar},
                         {"action", item.action},
                         {"message", item.message},
                         {"location", item.location},
                         {"thread", item.thread},
                         {"likes", item.likes},
                         {"comments", item.comments},
                         {"shares", item.shares},
                         {"liked", item.liked},
                         {"pictures", pictures},
                         {"resource", item.resource},
                         {"resourceId", item.resourceId},
                         {"resourceName", item.resourceName},
                         {"resourceCover", item.resourceCover},
                         {"resourceDetail", item.resourceDetail},
                         {"song", SongJson::write(item.song)},
                         {"forwardUser", item.forwardUser},
                         {"forwardMessage", item.forwardMessage}});
    }
    return data({{"items", items},
                 {"more", feed.more},
                 {"loading", feed.loading},
                 {"posting", feed.posting},
                 {"problem", feed.problem}});
}

+ (void)moreEvents {
    Events::more();
}

+ (void)refreshEvents {
    Events::refresh();
}

+ (void)likeEvent:(int64_t)eventId on:(BOOL)on {
    Events::like(eventId, on);
}

+ (void)publishEvent:(NSString*)message song:(int64_t)songId {
    Events::publish(text(message), songId, [](bool ok) {
        Notices::add(ok ? Notices::Kind::Done : Notices::Kind::Failed, ok ? "动态已发布" : "发布失败，请稍后重试",
                     2500);
        if (ok) {
            Events::refresh();
        }
    });
}

#pragma mark Messages

+ (NSData*)inbox {
    const Messages::Inbox& state = Messages::inbox();
    json items = json::array();
    for (const Messages::Conversation& item : state.items) {
        items.push_back({{"user", item.user},
                         {"nickname", item.nickname},
                         {"avatar", item.avatar},
                         {"time", item.time},
                         {"preview", item.preview},
                         {"unread", item.unread}});
    }
    return data({{"items", items},
                 {"more", state.more},
                 {"loading", state.loading},
                 {"loaded", state.loaded},
                 {"problem", state.problem}});
}

+ (void)refreshInbox {
    Messages::refreshInbox();
}

+ (void)moreInbox {
    Messages::moreInbox();
}

+ (NSData*)messageThread:(int64_t)userId {
    const Messages::Thread& state = Messages::thread(userId);
    json items = json::array();
    for (const Messages::Message& item : state.messages) {
        items.push_back({{"id", item.id}, {"time", item.time}, {"mine", item.mine}, {"content", content(item.content)}});
    }
    return data({{"user", state.user},
                 {"nickname", state.nickname},
                 {"avatar", state.avatar},
                 {"messages", items},
                 {"more", state.more},
                 {"loading", state.loading},
                 {"loaded", state.loaded},
                 {"sending", state.sending},
                 {"revision", state.revision},
                 {"problem", state.problem}});
}

+ (void)openThread:(int64_t)userId nickname:(NSString*)nickname avatar:(NSString*)avatar {
    Messages::open(userId, text(nickname), text(avatar));
}

+ (void)olderMessages:(int64_t)userId {
    Messages::older(userId);
}

+ (void)sendMessage:(NSString*)value to:(int64_t)userId {
    Messages::send(userId, text(value), [](bool ok) {
        if (!ok) {
            Notices::add(Notices::Kind::Failed, "发送失败，请稍后重试", 3000);
        }
    });
}

+ (NSData*)notices:(NSInteger)value {
    const Messages::Feed& feed = Messages::feed(box(value));
    json items = json::array();
    for (const Messages::Notice& item : feed.items) {
        items.push_back({{"key", item.key},
                         {"time", item.time},
                         {"user", item.user},
                         {"nickname", item.nickname},
                         {"avatar", item.avatar},
                         {"action", item.action},
                         {"text", item.text},
                         {"quote", item.quote},
                         {"subject", item.subject},
                         {"cover", item.cover},
                         {"target", targetName(item.target)},
                         {"resource", item.resource}});
    }
    return data({{"items", items},
                 {"more", feed.more},
                 {"loading", feed.loading},
                 {"loaded", feed.loaded},
                 {"problem", feed.problem}});
}

+ (void)refreshNotices:(NSInteger)value {
    Messages::refreshFeed(box(value));
}

+ (void)moreNotices:(NSInteger)value {
    Messages::moreFeed(box(value));
}

+ (NSData*)messageCounts {
    const Messages::Counts& counts = Messages::counts();
    return data({{"messages", counts.messages},
                 {"comments", counts.comments},
                 {"mentions", counts.mentions},
                 {"notices", counts.notices},
                 {"unread", Messages::unread()}});
}

+ (void)setViewingMessages:(int64_t)userId {
    viewingMessages = userId;
}

#pragma mark Users and account

+ (NSData*)user:(int64_t)userId {
    const Users::Detail& detail = Users::get(userId);
    return data({{"id", detail.id},
                 {"nickname", detail.nickname},
                 {"avatar", detail.avatar},
                 {"background", detail.background},
                 {"signature", detail.signature},
                 {"level", detail.level},
                 {"gender", detail.gender},
                 {"birthday", detail.birthday},
                 {"province", detail.province},
                 {"city", detail.city},
                 {"follows", detail.follows},
                 {"fans", detail.fans},
                 {"playlistCount", detail.playlistCount},
                 {"listened", detail.listened},
                 {"artistId", detail.artistId},
                 {"followed", detail.followed},
                 {"loading", detail.loading},
                 {"loaded", detail.loaded},
                 {"problem", detail.problem}});
}

+ (void)openUser:(int64_t)userId {
    Users::open(userId);
}

+ (NSData*)userPlaylists:(int64_t)userId {
    const Users::PlaylistList& state = Users::playlists(userId);
    return data({{"created", playlists(state.created)},
                 {"collected", playlists(state.collected)},
                 {"more", state.more},
                 {"loading", state.loading},
                 {"problem", state.problem}});
}

+ (void)moreUserPlaylists:(int64_t)userId {
    Users::morePlaylists(userId);
}

+ (NSData*)userFollows:(int64_t)userId {
    return data(people(Users::follows(userId)));
}

+ (void)moreUserFollows:(int64_t)userId {
    Users::moreFollows(userId);
}

+ (NSData*)userFans:(int64_t)userId {
    return data(people(Users::fans(userId)));
}

+ (void)moreUserFans:(int64_t)userId {
    Users::moreFans(userId);
}

+ (void)followUser:(int64_t)userId on:(BOOL)on {
    Users::follow(userId, on);
}

+ (NSData*)userRecord:(int64_t)userId week:(BOOL)week {
    const Users::Record& record = Users::record(userId, week);
    return data({{"songs", songs(record.songs)},
                 {"counts", record.counts},
                 {"loading", record.loading},
                 {"loaded", record.loaded},
                 {"problem", record.problem}});
}

+ (void)reloadUserRecord:(int64_t)userId week:(BOOL)week {
    Users::reloadRecord(userId, week);
}

+ (NSData*)checkin {
    const Checkin::Status& status = Checkin::status();
    json milestones = json::array();
    for (const Checkin::Milestone& item : status.milestones) {
        milestones.push_back({{"day", item.day}, {"claimed", item.claimed}});
    }
    json days = json::array();
    for (const Checkin::Day& item : status.musicDays) {
        days.push_back({{"label", item.label}, {"done", item.done}, {"today", item.today}});
    }
    return data({{"fetched", status.fetched},
                 {"loaded", status.loaded},
                 {"signedToday", status.signedToday},
                 {"streak", status.streak},
                 {"milestones", milestones},
                 {"musicLoaded", status.musicLoaded},
                 {"musicSignedToday", status.musicSignedToday},
                 {"musicText", status.musicText},
                 {"musicDays", days},
                 {"levelLoaded", status.levelLoaded},
                 {"level", status.level},
                 {"progress", status.progress},
                 {"nowPlay", status.nowPlay},
                 {"nextPlay", status.nextPlay},
                 {"nowLogin", status.nowLogin},
                 {"nextLogin", status.nextLogin},
                 {"levelFull", status.levelFull},
                 {"signing", Checkin::signing()},
                 {"musicSigning", Checkin::musicSigning()},
                 {"auto", Checkin::autoEnabled()}});
}

+ (void)refreshCheckin:(BOOL)force {
    Checkin::refresh(force);
}

+ (void)checkinSign {
    Checkin::sign();
}

+ (void)checkinMusicSign {
    Checkin::musicSign();
}

+ (void)setAutoCheckin:(BOOL)on {
    Checkin::setAuto(on);
}

+ (void)refreshMembership {
    Account::refreshMembership();
}

+ (NSData*)regions {
    json out = json::array();
    for (const Profile::Province& province : Profile::regions()) {
        json cities = json::array();
        for (const Profile::City& city : province.cities) {
            cities.push_back({{"id", city.id}, {"name", city.name}});
        }
        out.push_back({{"id", province.id}, {"name", province.name}, {"cities", cities}});
    }
    return data({{"provinces", out}, {"loading", Profile::regionsLoading()}});
}

+ (BOOL)savingProfile {
    return Profile::saving();
}

+ (void)saveProfileNickname:(NSString*)nickname signature:(NSString*)signature gender:(NSInteger)gender
                   birthday:(int64_t)birthday province:(NSInteger)province city:(NSInteger)city {
    b_music_base_ncm::UserProfileUpdate update;
    update.nickname = text(nickname);
    update.signature = text(signature);
    update.gender = (int) gender;
    update.birthday = birthday;
    update.province = (int) province;
    update.city = (int) city;
    Profile::save(update, [](const std::string& problem) {
        if (problem.empty()) {
            Notices::add(Notices::Kind::Done, "资料已保存", 2000);
        } else {
            Notices::add(Notices::Kind::Failed, problem, 3000);
        }
    });
}

#pragma mark MV

+ (NSData*)mv:(int64_t)mvId {
    auto found = mvStates.find(mvId);
    if (found == mvStates.end()) {
        return data({{"loading", false}, {"loaded", false}});
    }
    const Mv& state = found->second;
    return data({{"id", mvId},
                 {"loading", state.loading},
                 {"loaded", state.loaded},
                 {"problem", state.problem},
                 {"name", state.info.name},
                 {"artist", state.info.artist_name},
                 {"artistId", state.info.artist_id},
                 {"cover", state.info.cover_url},
                 {"plays", state.info.play_count},
                 {"durationMs", state.info.duration_ms},
                 {"published", state.info.publish_time},
                 {"description", state.desc},
                 {"comments", state.comments},
                 {"subscribers", state.subscribers},
                 {"subscribed", state.subscribed},
                 {"resolutions", state.resolutions},
                 {"related", BridgeJson::mvs(state.related)},
                 {"streaming", state.streaming},
                 {"url", state.url},
                 {"resolution", state.resolution},
                 {"streamProblem", state.streamProblem}});
}

+ (void)openMv:(int64_t)mvId resolution:(NSInteger)resolution {
    if (mvId <= 0) {
        return;
    }
    Mv& state = mvStates[mvId];
    int wanted = (int) resolution;
    if (!state.loaded && !state.loading) {
        state.loading = true;
        state.problem.clear();
        MusicApi::request<b_music_base_ncm::MvDetailResult>(
                [mvId](MusicApi::Client& client) { return client.get_mv_detail(mvId); },
                [mvId, wanted](MusicApi::Result<b_music_base_ncm::MvDetailResult> result) {
                    Mv& state = mvStates[mvId];
                    state.loading = false;
                    if (!result) {
                        state.problem = "MV 加载失败";
                        return;
                    }
                    state.loaded = true;
                    state.info = result->info;
                    state.desc = result->desc;
                    state.comments = result->comment_count;
                    state.subscribers = result->sub_count;
                    state.subscribed = result->subscribed;
                    state.resolutions = result->available_resolutions;
                    std::sort(state.resolutions.begin(), state.resolutions.end());
                    state.resolutions.erase(std::unique(state.resolutions.begin(), state.resolutions.end()),
                                            state.resolutions.end());
                    int pick = state.resolutions.empty() ? 720 : state.resolutions.front();
                    for (int option : state.resolutions) {
                        if (option <= wanted) {
                            pick = std::max(pick, option);
                        }
                    }
                    stream(mvId, pick);
                });
        MusicApi::request<std::vector<b_music_base_ncm::MvBrief>>(
                [mvId](MusicApi::Client& client) { return client.get_similar_mvs(mvId); },
                [mvId](MusicApi::Result<std::vector<b_music_base_ncm::MvBrief>> result) {
                    if (!result) {
                        return;
                    }
                    Mv& state = mvStates[mvId];
                    state.related.clear();
                    for (const b_music_base_ncm::MvBrief& mv : *result) {
                        if (mv.id != mvId) {
                            state.related.push_back({mv.id, mv.name, mv.artist_name, mv.artist_id, mv.cover_url,
                                                     mv.play_count, mv.duration_ms, mv.publish_time});
                        }
                    }
                });
        return;
    }
    if (state.loaded && (wanted != state.resolution || state.url.empty())) {
        stream(mvId, wanted);
    }
}

+ (void)subscribeMv:(int64_t)mvId on:(BOOL)on {
    Mv& state = mvStates[mvId];
    state.subscribed = on;
    state.subscribers = std::max(0, state.subscribers + (on ? 1 : -1));
    bool value = on;
    MusicApi::request<bool>([mvId, value](MusicApi::Client& client) { return client.subscribe_mv(mvId, value); },
                            [mvId, value](MusicApi::Result<bool> result) {
                                if (result && *result) {
                                    Notices::add(Notices::Kind::Done, value ? "已收藏 MV" : "已取消收藏", 2000);
                                    return;
                                }
                                Mv& state = mvStates[mvId];
                                state.subscribed = !value;
                                state.subscribers = std::max(0, state.subscribers + (value ? -1 : 1));
                                Notices::add(Notices::Kind::Failed, "操作失败，请稍后重试", 3000);
                            });
}

#pragma mark Recognize, listen together, share, links

+ (NSData*)recognizer {
    json matches = json::array();
    for (const Recognizer::Match& match : Recognizer::matches()) {
        matches.push_back({{"song", SongJson::write(match.song)}, {"startMs", match.startMs}});
    }
    return data({{"phase", recognizerPhase(Recognizer::phase())},
                 {"seconds", Recognizer::seconds()},
                 {"level", Recognizer::level()},
                 {"matches", matches},
                 {"problem", Recognizer::problem()}});
}

+ (void)startRecognizer {
    Recognizer::setSource(Recognizer::Source::Microphone);
    Recognizer::start();
}

+ (void)stopRecognizer {
    Recognizer::stop();
}

+ (void)startRecognizerFed {
    Recognizer::startFed();
}

+ (void)feedRecognizer:(NSData*)samples {
    Recognizer::feed(static_cast<const float*>(samples.bytes), samples.length / sizeof(float));
}

+ (void)streamOfSong:(int64_t)songId done:(void (^)(NSString*))done {
    MusicApi::request<b_music_base_ncm::PlayUrlInfo>(
            [songId](MusicApi::Client& client) -> MusicApi::Result<b_music_base_ncm::PlayUrlInfo> {
                BMN_TRY_ASSIGN(const auto detail, client.get_song_detail(songId));
                return client.resolve_playable_url(detail, b_music_base_ncm::AudioLevel::Standard);
            },
            [done](MusicApi::Result<b_music_base_ncm::PlayUrlInfo> result) {
                done(result ? [NSString stringWithUTF8String:result->url.c_str()] : @"");
            });
}

+ (NSData*)together {
    const Together::Room& room = Together::room();
    const Together::Friends& friends = Together::friends();
    json items = json::array();
    for (const Together::Friend& item : friends.items) {
        items.push_back({{"user", member(item.user)},
                         {"online", item.online},
                         {"reason", item.reason},
                         {"inviting", item.inviting},
                         {"invited", item.invited}});
    }
    return data({{"stage", togetherStage(room.stage)},
                 {"host", room.host},
                 {"id", room.id},
                 {"partner", member(room.partner)},
                 {"problem", room.problem},
                 {"linked", room.linked},
                 {"active", Together::active()},
                 {"link", Together::active() ? Together::link() : std::string()},
                 {"friends", items},
                 {"friendsLoading", friends.loading},
                 {"friendsLoaded", friends.loaded},
                 {"friendsProblem", friends.problem}});
}

+ (void)createRoom {
    Together::create();
}

+ (void)joinRoom:(NSString*)value {
    Together::join(text(value));
}

+ (BOOL)recognizesRoom:(NSString*)value {
    return Together::recognizes(text(value));
}

+ (void)leaveRoom {
    Together::leave();
}

+ (void)loadTogetherFriends {
    Together::loadFriends();
}

+ (void)inviteToRoom:(int64_t)userId {
    Together::invite(userId);
}

+ (NSData*)shareContacts {
    const Share::Contacts& state = Share::contacts();
    json items = json::array();
    for (const Share::Contact& item : state.items) {
        items.push_back({{"id", item.id},
                         {"nickname", item.nickname},
                         {"avatar", item.avatar},
                         {"recent", item.recent}});
    }
    return data({{"items", items},
                 {"more", state.more},
                 {"loading", state.loading},
                 {"loaded", state.loaded},
                 {"problem", state.problem}});
}

+ (void)moreShareContacts {
    Share::moreContacts();
}

+ (void)refreshShareContacts {
    Share::refreshContacts();
}

+ (void)share:(NSInteger)kind target:(int64_t)target to:(NSArray<NSNumber*>*)list note:(NSString*)note {
    Share::Kind shared = kind == 1 ? Share::Kind::Playlist : kind == 2 ? Share::Kind::Album : Share::Kind::Song;
    Share::send(shared, target, idsFrom(list), text(note), [](bool ok, const std::string& problem) {
        if (ok) {
            Notices::add(Notices::Kind::Done, "已分享", 2000);
        } else {
            Notices::add(Notices::Kind::Failed, problem.empty() ? "分享失败，请稍后重试" : problem, 3000);
        }
    });
}

+ (void)resolveLink:(NSString*)value {
    std::string raw = text(value);
    int serial = ++resolved.serial;
    Links::Target parsed = Links::parse(raw);
    if (parsed.kind != Links::Kind::None || !Links::shortened(raw)) {
        settle(serial, parsed);
        return;
    }
    resolved.pending = true;
    resolved.kind.clear();
    resolved.id = 0;
    resolved.song = nullptr;
    Links::resolve(raw, [serial](Links::Target target) {
        if (serial == resolved.serial) {
            settle(serial, target);
        }
    });
}

+ (NSData*)resolvedLink {
    json out = {{"pending", resolved.pending}, {"kind", resolved.kind}, {"id", resolved.id}, {"serial", resolved.serial}};
    if (!resolved.song.is_null()) {
        out["song"] = resolved.song;
    }
    return data(out);
}

#pragma mark Comment floors

+ (NSData*)floor:(BMCommentKind)kind target:(int64_t)target parent:(int64_t)parent {
    const Comments::Thread& thread = Comments::thread(commentKind(kind), target);
    auto found = thread.floors.find(parent);
    if (found == thread.floors.end()) {
        return data({{"items", json::array()},
                     {"total", 0},
                     {"open", false},
                     {"more", false},
                     {"loading", false},
                     {"problem", ""}});
    }
    const Comments::Floor& floor = found->second;
    json items = json::array();
    for (const Comments::Comment& item : floor.items) {
        items.push_back(comment(item));
    }
    return data({{"items", items},
                 {"total", floor.total},
                 {"open", floor.open},
                 {"more", floor.more},
                 {"loading", floor.loading},
                 {"problem", floor.problem}});
}

+ (void)toggleFloor:(BMCommentKind)kind target:(int64_t)target parent:(int64_t)parent {
    Comments::toggleFloor(commentKind(kind), target, parent);
}

+ (void)moreFloor:(BMCommentKind)kind target:(int64_t)target parent:(int64_t)parent {
    Comments::moreFloor(commentKind(kind), target, parent);
}

+ (void)removeComment:(int64_t)commentId kind:(BMCommentKind)kind target:(int64_t)target parent:(int64_t)parent {
    Comments::remove(commentKind(kind), target, commentId, parent);
}

+ (void)replyComment:(NSString*)value kind:(BMCommentKind)kind target:(int64_t)target replyTo:(int64_t)replyTo
              parent:(int64_t)parent {
    Comments::post(commentKind(kind), target, text(value), replyTo, parent, [](bool ok) {
        if (!ok) {
            Notices::add(Notices::Kind::Failed, "评论发送失败", 3000);
        }
    });
}

+ (NSData*)emoticons {
    json out = json::array();
    for (const auto& [code, name] : Comments::emoticonCodes()) {
        out.push_back({{"code", code}, {"name", name}});
    }
    return data(out);
}

@end
