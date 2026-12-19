#import "BMKit.h"

#include "BridgeHooks.h"
#include "BridgeJson.h"
#include "CaBundle.h"

#include "app/music/Account.h"
#include "app/music/Albums.h"
#include "app/music/Artists.h"
#include "app/music/Comments.h"
#include "app/music/Featured.h"
#include "app/music/Home.h"
#include "app/music/Library.h"
#include "app/music/Login.h"
#include "app/music/Lyrics.h"
#include "app/music/MusicApi.h"
#include "app/music/MusicSearch.h"
#include "app/music/Playlists.h"
#include "app/music/Shelf.h"
#include "app/music/SongInfo.h"
#include "app/music/SongJson.h"
#include "app/player/MediaControls.h"
#include "app/player/Player.h"
#include "app/system/AppInfo.h"
#include "app/system/Config.h"
#include "app/system/Json.h"
#include "app/system/Paths.h"
#include "app/system/Services.h"

#include <nlohmann/json.hpp>

#include <csignal>
#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <string>
#include <system_error>
#include <vector>

using nlohmann::json;
using namespace BridgeJson;

namespace {
    bool running = false;

    void installCaBundle() {
        std::error_code ec;
        std::filesystem::path folder = Paths::cacheDirectory();
        std::filesystem::create_directories(folder, ec);
        std::filesystem::path file = folder / "cacert.pem";
        if (std::filesystem::file_size(file, ec) != CaBundle::pemSize || ec) {
            std::ofstream out(file, std::ios::binary | std::ios::trunc);
            out.write((const char*) CaBundle::pem, CaBundle::pemSize);
        }
        setenv("CURL_CA_BUNDLE", file.c_str(), 1);
    }

    const char* stateName(Player::State state) {
        switch (state) {
            case Player::State::Loading: return "loading";
            case Player::State::Playing: return "playing";
            case Player::State::Paused: return "paused";
            default: return "idle";
        }
    }

    const char* lyricState(Lyrics::State state) {
        switch (state) {
            case Lyrics::State::Loading: return "loading";
            case Lyrics::State::Ready: return "ready";
            case Lyrics::State::Missing: return "missing";
            case Lyrics::State::Instrumental: return "instrumental";
            case Lyrics::State::Failed: return "failed";
            default: return "idle";
        }
    }

    const char* membership(Account::Membership value) {
        switch (value) {
            case Account::Membership::Free: return "free";
            case Account::Membership::Package: return "package";
            case Account::Membership::Vip: return "vip";
            case Account::Membership::Svip: return "svip";
            default: return "unknown";
        }
    }

    MusicSearch::Kind searchKind(BMSearchKind kind) {
        int value = (int) kind;
        return value >= 0 && value < MusicSearch::KIND_COUNT ? (MusicSearch::Kind) value : MusicSearch::Kind::Songs;
    }

    Comments::Kind commentKind(BMCommentKind kind) {
        switch (kind) {
            case BMCommentKindPlaylist: return Comments::Kind::Playlist;
            case BMCommentKindAlbum: return Comments::Kind::Album;
            case BMCommentKindEvent: return Comments::Kind::Event;
            case BMCommentKindMv: return Comments::Kind::Mv;
            default: return Comments::Kind::Song;
        }
    }
}

@implementation BMKit

#pragma mark Lifecycle

+ (void)start {
    if (running) {
        return;
    }
    std::signal(SIGPIPE, SIG_IGN);
    installCaBundle();
    running = true;
    bridgeInstallNotices();
    Services::start();
    MediaControls::start(nullptr);
}

+ (BOOL)started {
    return running;
}

+ (void)poll {
    if (running) {
        Services::poll();
        bridgeTick();
    }
}

+ (void)persist {
    if (!running) {
        return;
    }
    Player::remember();
    if (Account::signedIn()) {
        MusicApi::saveSession();
    }
    Config::save();
}

+ (void)stop {
    if (!running) {
        return;
    }
    Config::save();
    MediaControls::stop();
    Services::stop();
    running = false;
}

+ (NSString*)version {
    return [NSString stringWithUTF8String:AppInfo::VERSION];
}

+ (NSString*)dataDirectory {
    return [NSString stringWithUTF8String:Paths::dataDirectory().string().c_str()];
}

#pragma mark Snapshots

+ (NSData*)account {
    const Account::Profile& profile = Account::profile();
    return data({{"signedIn", Account::signedIn()},
                 {"restoring", Account::restoring()},
                 {"userId", profile.userId},
                 {"nickname", profile.nickname},
                 {"avatar", profile.avatar},
                 {"detail", profile.detail},
                 {"membership", membership(profile.membership)},
                 {"vipLevel", profile.vipLevel},
                 {"membershipExpire", profile.membershipExpire}});
}

+ (NSData*)login {
    return data({{"busy", Login::busy()},
                 {"problem", Login::problem()},
                 {"sending", Login::sending()},
                 {"cooldown", Login::smsCooldown()}});
}

+ (NSData*)home {
    const Home::State& state = Home::state();
    json sections = json::array();
    for (const Home::Section& section : state.sections) {
        sections.push_back({{"code", section.code},
                            {"title", section.title},
                            {"playlists", playlists(section.playlists)},
                            {"songs", songs(section.songs)}});
    }
    return data({{"loading", state.loading},
                 {"loaded", state.loaded},
                 {"problem", state.problem},
                 {"sections", sections}});
}

+ (NSData*)daily {
    const Home::Daily& state = Home::daily();
    return data({{"loading", state.loading},
                 {"loaded", state.loaded},
                 {"problem", state.problem},
                 {"day", state.day},
                 {"songs", songs(state.songs)}});
}

+ (NSData*)radar {
    const Home::Radar& state = Home::radar();
    return data({{"name", state.name},
                 {"cover", state.cover},
                 {"hint", state.hint},
                 {"loading", state.loading},
                 {"loaded", state.loaded},
                 {"songs", songs(state.songs)}});
}

+ (NSData*)charts {
    const Featured::Charts& state = Featured::charts();
    auto list = [](const std::vector<Featured::Chart>& charts) {
        json out = json::array();
        for (const Featured::Chart& chart : charts) {
            json preview = json::array();
            for (const Featured::Preview& item : chart.preview) {
                preview.push_back({{"name", item.name}, {"artist", item.artist}});
            }
            out.push_back({{"id", chart.id},
                           {"name", chart.name},
                           {"cover", chart.cover},
                           {"update", chart.update},
                           {"plays", chart.plays},
                           {"preview", preview}});
        }
        return out;
    };
    return data({{"loading", state.loading},
                 {"loaded", state.loaded},
                 {"problem", state.problem},
                 {"official", list(state.official)},
                 {"others", list(state.others)}});
}

+ (NSData*)plaza:(NSString*)category {
    const Featured::Plaza& state = Featured::plaza(text(category), false);
    return data({{"loading", state.loading},
                 {"more", state.more},
                 {"problem", state.problem},
                 {"playlists", playlists(state.playlists)}});
}

+ (NSData*)latestAlbums:(NSString*)area {
    const Featured::Albums& state = Featured::albums(text(area));
    return data({{"loading", state.loading},
                 {"more", state.more},
                 {"problem", state.problem},
                 {"albums", albums(state.albums)}});
}

+ (NSData*)library {
    return data({{"created", shelfPlaylists(Library::created())},
                 {"subscribed", shelfPlaylists(Library::subscribed())},
                 {"liked", Library::liked()}});
}

+ (NSData*)playlist:(int64_t)playlistId {
    const Playlists::Detail& detail = Playlists::get(playlistId);
    return data({{"id", detail.id},
                 {"name", detail.name},
                 {"cover", detail.cover},
                 {"description", detail.description},
                 {"tags", detail.tags},
                 {"secret", detail.secret},
                 {"creator", detail.creator},
                 {"creatorAvatar", detail.creatorAvatar},
                 {"creatorId", detail.creatorId},
                 {"plays", detail.plays},
                 {"created", detail.created},
                 {"trackCount", detail.trackCount},
                 {"commentCount", detail.commentCount},
                 {"subscribedCount", detail.subscribedCount},
                 {"tracks", songs(detail.tracks)},
                 {"loading", detail.loading},
                 {"loaded", detail.loaded},
                 {"fetching", detail.fetching},
                 {"more", detail.more()},
                 {"problem", detail.problem}});
}

+ (NSData*)album:(int64_t)albumId {
    const Albums::Detail& detail = Albums::get(albumId);
    return data({{"id", detail.id},
                 {"name", detail.name},
                 {"cover", detail.cover},
                 {"description", detail.description},
                 {"company", detail.company},
                 {"kind", detail.kind},
                 {"artists", detail.artists},
                 {"artistIds", detail.artistIds},
                 {"artistNames", detail.artistNames},
                 {"published", detail.published},
                 {"size", detail.size},
                 {"comments", detail.comments},
                 {"subscribed", detail.subscribed},
                 {"subscribers", detail.subscribers},
                 {"tracks", songs(detail.tracks)},
                 {"loading", detail.loading},
                 {"loaded", detail.loaded},
                 {"problem", detail.problem}});
}

+ (NSData*)artist:(int64_t)artistId {
    const Artists::Detail& detail = Artists::get(artistId);
    return data({{"id", detail.id},
                 {"name", detail.name},
                 {"alias", detail.alias},
                 {"avatar", detail.avatar},
                 {"cover", detail.cover},
                 {"brief", detail.brief},
                 {"identity", detail.identity},
                 {"songCount", detail.songCount},
                 {"albumCount", detail.albumCount},
                 {"mvCount", detail.mvCount},
                 {"followed", detail.followed},
                 {"songs", songs(detail.songs)},
                 {"loading", detail.loading},
                 {"loaded", detail.loaded},
                 {"problem", detail.problem}});
}

+ (NSData*)artistAlbums:(int64_t)artistId {
    const Artists::AlbumList& list = Artists::albums(artistId);
    return data({{"albums", albums(list.items)},
                 {"more", list.more},
                 {"loading", list.loading},
                 {"problem", list.problem}});
}

+ (NSData*)searchHot {
    json words = json::array();
    for (const MusicSearch::HotWord& word : MusicSearch::hotWords()) {
        words.push_back({{"word", word.word}, {"note", word.note}, {"marked", word.marked}});
    }
    return data({{"words", words}, {"hintWord", MusicSearch::hintWord()}, {"hintQuery", MusicSearch::hintQuery()}});
}

+ (NSData*)searchSuggest {
    const MusicSearch::Results& results = MusicSearch::results();
    return data({{"searching", MusicSearch::searching()},
                 {"problem", MusicSearch::problem()},
                 {"suggestions", results.suggestions},
                 {"songs", songs(results.songs)},
                 {"artists", artists(results.artists)},
                 {"albums", albums(results.albums)},
                 {"playlists", playlists(results.playlists)}});
}

+ (NSData*)searchListing:(BMSearchKind)kind {
    const MusicSearch::Listing& listing = MusicSearch::listing(searchKind(kind));
    return data({{"query", MusicSearch::current()},
                 {"songs", songs(listing.songs)},
                 {"playlists", playlists(listing.playlists)},
                 {"albums", albums(listing.albums)},
                 {"artists", artists(listing.artists)},
                 {"users", users(listing.users)},
                 {"podcasts", podcasts(listing.podcasts)},
                 {"mvs", mvs(listing.mvs)},
                 {"voices", voices(listing.voices)},
                 {"more", listing.more},
                 {"loading", listing.loading},
                 {"started", listing.started},
                 {"problem", listing.problem}});
}

+ (NSData*)player {
    const MusicSearch::Song* song = Player::current();
    json qualities = json::array();
    for (int i = 0; i < Player::QUALITY_COUNT; i++) {
        Player::Quality quality = (Player::Quality) i;
        qualities.push_back({{"name", Player::qualityName(quality)}, {"allowed", Player::canSetQuality(quality)}});
    }
    return data({{"state", stateName(Player::state())},
                 {"waiting", Player::waiting()},
                 {"song", song != nullptr ? SongJson::write(*song) : json(nullptr)},
                 {"index", Player::current() != nullptr ? (int) Player::index() : -1},
                 {"count", Player::queue().size()},
                 {"buffered", Player::buffered()},
                 {"mode", (int) Player::mode()},
                 {"modeName", Player::modeName(Player::mode())},
                 {"quality", (int) Player::quality()},
                 {"qualities", qualities},
                 {"level", Player::level()},
                 {"trial", Player::trial()},
                 {"liked", song != nullptr && Library::likes(song->id)},
                 {"likes", Player::likes()},
                 {"volume", Player::volume()},
                 {"speed", Player::speed()}});
}

+ (NSData*)queue {
    return data(songs(Player::queue()));
}

+ (NSData*)settings {
    return data({{"quality", (int) Player::quality()},
                 {"unblock", Player::unblock()},
                 {"fade", Player::fade()},
                 {"automix", Player::automix()},
                 {"volumeBalance", Player::volumeBalance()},
                 {"previousRestarts", Player::previousAction() == Player::PreviousAction::Restart},
                 {"speed", Player::speed()},
                 {"lyricScript", (int) Lyrics::script()},
                 {"lyricPriority", (int) Lyrics::priority()},
                 {"roamTaste", (int) Player::taste()},
                 {"downloadQuality", Config::data().value("downloadQuality", -1)},
                 {"lyricTranslation", Json::boolean(Config::data(), "lyricTranslation", true)},
                 {"fixFuck", Json::boolean(Config::data(), "fixFuck", true)},
                 {"lyricMode", Json::text(Config::data(), "lyricMode", "scroll")}});
}

+ (NSData*)lyrics {
    json lines = json::array();
    for (const Lyrics::Line& line : Lyrics::lines()) {
        lines.push_back({{"start", line.start},
                         {"duration", line.duration},
                         {"text", line.text},
                         {"translation", line.translation},
                         {"roman", line.roman},
                         {"interlude", line.interlude},
                         {"credit", line.credit},
                         {"duet", line.duet},
                         {"background", line.background},
                         {"backgroundWords", words(line.backgroundWords)},
                         {"backgroundTranslation", line.backgroundTranslation},
                         {"words", words(line.words)}});
    }
    return data({{"state", lyricState(Lyrics::state())},
                 {"song", Lyrics::song()},
                 {"synced", Lyrics::synced()},
                 {"dynamic", Lyrics::dynamic()},
                 {"translated", Lyrics::translated()},
                 {"revision", Lyrics::revision()},
                 {"lines", lines}});
}

+ (NSData*)comments:(BMCommentKind)kind target:(int64_t)target {
    const Comments::Thread& thread = Comments::thread(commentKind(kind), target);
    json items = json::array();
    for (const Comments::Comment& item : thread.items) {
        items.push_back(comment(item));
    }
    return data({{"items", items},
                 {"total", thread.total},
                 {"more", thread.more},
                 {"loading", thread.loading},
                 {"posting", thread.posting},
                 {"problem", thread.problem}});
}

+ (NSData*)recent {
    const Shelf::Recent& recent = Shelf::recent();
    json items = json::array();
    for (const Shelf::Played& item : recent.items) {
        items.push_back({{"song", SongJson::write(item.song)}, {"playedAt", item.playedAt}});
    }
    return data({{"items", items},
                 {"loading", recent.loading},
                 {"loaded", recent.loaded},
                 {"problem", recent.problem}});
}

+ (NSData*)songInfo:(int64_t)songId {
    const SongInfo::Info& info = SongInfo::info(songId);
    json facts = json::array();
    for (const SongInfo::Fact& fact : info.facts) {
        facts.push_back({{"title", fact.title}, {"values", fact.values}});
    }
    return data({{"facts", facts},
                 {"similar", songs(info.similar)},
                 {"playlists", playlists(info.playlists)},
                 {"loading", info.pending > 0},
                 {"loaded", info.loaded},
                 {"problem", info.problem}});
}

+ (double)position {
    return Player::position();
}

+ (double)duration {
    return Player::duration();
}

+ (BOOL)playing {
    return Player::state() == Player::State::Playing;
}

+ (NSUInteger)lyricsRevision {
    return Lyrics::revision();
}

+ (BOOL)likes:(int64_t)songId {
    return Library::likes(songId);
}

+ (BOOL)signedIn {
    return Account::signedIn();
}

#pragma mark Account

+ (void)sendSms:(NSString*)phone {
    Login::sendSms(text(phone));
}

+ (void)loginWithPhone:(NSString*)phone password:(NSString*)password {
    Login::withPassword(text(phone), text(password));
}

+ (void)loginWithPhone:(NSString*)phone captcha:(NSString*)captcha {
    Login::withCaptcha(text(phone), text(captcha));
}

+ (void)loginWithEmail:(NSString*)email password:(NSString*)password {
    Login::withEmail(text(email), text(password));
}

+ (void)clearLoginProblem {
    Login::clearProblem();
}

+ (void)signOut {
    Account::signOut();
}

#pragma mark Catalogue

+ (void)refreshHome {
    Home::refresh();
}

+ (void)refreshCharts {
    Featured::refreshCharts();
}

+ (void)morePlaza:(NSString*)category {
    Featured::morePlaza(text(category), false);
}

+ (void)moreLatestAlbums:(NSString*)area {
    Featured::moreAlbums(text(area));
}

+ (void)refreshLibrary {
    Library::refresh();
}

+ (void)like:(int64_t)songId on:(BOOL)on {
    const MusicSearch::Song* song = Player::current();
    Library::like(songId, on, song != nullptr && song->id == songId ? song->name : std::string());
}

+ (void)subscribePlaylist:(int64_t)playlistId name:(NSString*)name cover:(NSString*)cover on:(BOOL)on {
    Library::subscribe({playlistId, text(name), text(cover)}, on);
}

+ (BOOL)ownsPlaylist:(int64_t)playlistId {
    return Library::owns(playlistId);
}

+ (BOOL)subscribesPlaylist:(int64_t)playlistId {
    return Library::subscribes(playlistId);
}

+ (void)createPlaylist:(NSString*)name secret:(BOOL)secret {
    Library::create(text(name), secret, [](std::int64_t, const std::string&) { Library::refresh(); });
}

+ (void)deletePlaylist:(int64_t)playlistId {
    Playlists::remove(playlistId);
}

+ (void)addSongs:(NSArray<NSNumber*>*)songIds toPlaylist:(int64_t)playlistId {
    Playlists::addTracks(playlistId, idsFrom(songIds));
}

+ (void)removeSongs:(NSArray<NSNumber*>*)songIds fromPlaylist:(int64_t)playlistId {
    Playlists::removeTracks(playlistId, idsFrom(songIds));
}

+ (void)openPlaylist:(int64_t)playlistId {
    Playlists::open(playlistId);
}

+ (void)morePlaylist:(int64_t)playlistId {
    Playlists::more(playlistId);
}

+ (void)openAlbum:(int64_t)albumId {
    Albums::open(albumId);
}

+ (void)subscribeAlbum:(int64_t)albumId on:(BOOL)on {
    Albums::subscribe(albumId, on);
}

+ (void)openArtist:(int64_t)artistId {
    Artists::open(artistId);
}

+ (void)moreArtistAlbums:(int64_t)artistId {
    Artists::moreAlbums(artistId);
}

+ (void)followArtist:(int64_t)artistId on:(BOOL)on {
    Artists::follow(artistId, on);
}

+ (void)refreshRecent {
    Shelf::refreshRecent();
}

+ (void)reloadSongInfo:(int64_t)songId {
    SongInfo::reload(songId);
}

#pragma mark Search

+ (void)suggest:(NSString*)value {
    MusicSearch::query(text(value));
}

+ (void)search:(NSString*)value {
    MusicSearch::begin(text(value));
}

+ (void)loadSearch:(BMSearchKind)kind {
    MusicSearch::load(searchKind(kind));
}

+ (void)moreSearch:(BMSearchKind)kind {
    MusicSearch::more(searchKind(kind));
}

+ (void)retrySearch:(BMSearchKind)kind {
    MusicSearch::retry(searchKind(kind));
}

+ (void)clearSearch {
    MusicSearch::clear();
}

#pragma mark Comments

+ (void)moreComments:(BMCommentKind)kind target:(int64_t)target {
    Comments::more(commentKind(kind), target);
}

+ (void)likeComment:(int64_t)commentId kind:(BMCommentKind)kind target:(int64_t)target on:(BOOL)on {
    Comments::like(commentKind(kind), target, commentId, on);
}

+ (void)postComment:(NSString*)content kind:(BMCommentKind)kind target:(int64_t)target replyTo:(int64_t)replyTo {
    Comments::post(commentKind(kind), target, text(content), replyTo, 0, nullptr);
}

#pragma mark Player

+ (void)play:(NSData*)list index:(NSInteger)index {
    std::vector<MusicSearch::Song> chosen = songsFrom(list);
    if (chosen.empty()) {
        return;
    }
    size_t at = index >= 0 && (size_t) index < chosen.size() ? (size_t) index : 0;
    Player::play(chosen, at);
}

+ (void)playNext:(NSData*)list {
    std::vector<MusicSearch::Song> chosen = songsFrom(list);
    if (!chosen.empty()) {
        Player::playNext(chosen);
    }
}

+ (void)jump:(NSInteger)index {
    if (index >= 0 && (size_t) index < Player::queue().size()) {
        Player::jump((size_t) index);
    }
}

+ (void)removeFromQueue:(NSInteger)index {
    if (index >= 0 && (size_t) index < Player::queue().size()) {
        Player::remove((size_t) index);
    }
}

+ (void)clearQueue {
    Player::clear();
}

+ (void)toggle {
    Player::toggle();
}

+ (void)pause {
    Player::pause();
}

+ (void)resume {
    Player::resume();
}

+ (void)next {
    Player::next();
}

+ (void)previous {
    Player::previous();
}

+ (void)seek:(double)seconds {
    Player::seek(seconds);
}

+ (void)roam {
    Player::roam();
}

+ (void)dislike {
    Player::dislike();
}

+ (void)setMode:(NSInteger)mode {
    if (mode >= 0 && mode < Player::MODE_COUNT) {
        Player::setMode((Player::Mode) mode);
    }
}

+ (void)setQuality:(NSInteger)quality {
    if (quality >= 0 && quality < Player::QUALITY_COUNT && Player::canSetQuality((Player::Quality) quality)) {
        Player::setQuality((Player::Quality) quality);
    }
}

+ (void)setVolume:(float)volume {
    Player::setVolume(volume);
}

+ (void)setSpeed:(double)speed {
    Player::setSpeed(speed);
}

+ (void)setUnblock:(BOOL)on {
    Player::setUnblock(on);
}

+ (void)setFade:(BOOL)on {
    Player::setFade(on);
}

+ (void)setAutomix:(BOOL)on {
    Player::setAutomix(on);
}

+ (void)setVolumeBalance:(BOOL)on {
    Player::setVolumeBalance(on);
}

+ (void)setPreviousRestarts:(BOOL)on {
    Player::setPreviousAction(on ? Player::PreviousAction::Restart : Player::PreviousAction::Previous);
}

+ (void)setLyricScript:(NSInteger)script {
    if (script >= 0 && script <= (NSInteger) Lyrics::Script::Traditional) {
        Lyrics::setScript((Lyrics::Script) script);
    }
}

+ (void)setLyricPriority:(NSInteger)priority {
    if (priority >= 0 && priority <= (NSInteger) Lyrics::Priority::Ncm) {
        Lyrics::setPriority((Lyrics::Priority) priority);
    }
}

+ (void)setRoamTaste:(NSInteger)taste {
    if (taste >= 0 && taste <= (NSInteger) Player::Taste::Explore) {
        Player::setTaste((Player::Taste) taste);
    }
}

+ (void)setDownloadQuality:(NSInteger)quality {
    if (quality < -1 || quality >= Player::QUALITY_COUNT ||
        (quality >= 0 && !Player::canSetQuality((Player::Quality) quality))) {
        return;
    }
    Config::data()["downloadQuality"] = (int) quality;
    Config::save();
}

+ (void)reloadLyrics {
    Lyrics::reload();
}

+ (void)retryLyrics {
    Lyrics::retry();
}

@end
