#import "BMKit.h"

#include "BridgeJson.h"

#include "app/music/Downloads.h"
#include "app/music/LocalMusic.h"
#include "app/music/Podcasts.h"
#include "app/music/Shelf.h"
#include "app/system/Platform.h"

#include <filesystem>
#include <string>
#include <vector>

using nlohmann::json;
using namespace BridgeJson;

namespace {
    json radio(const Podcasts::Radio& item) {
        return {{"id", item.id},
                {"name", item.name},
                {"cover", item.cover},
                {"host", item.host},
                {"hostId", item.hostId},
                {"category", item.category},
                {"description", item.description},
                {"hint", item.hint},
                {"programs", item.programs},
                {"subscribers", item.subscribers},
                {"plays", item.plays},
                {"subscribed", item.subscribed}};
    }

    json radios(const std::vector<Podcasts::Radio>& list) {
        json out = json::array();
        for (const Podcasts::Radio& item : list) {
            out.push_back(radio(item));
        }
        return out;
    }

    json programs(const std::vector<Podcasts::Program>& list) {
        json out = json::array();
        for (const Podcasts::Program& item : list) {
            out.push_back({{"id", item.id},
                           {"name", item.name},
                           {"cover", item.cover},
                           {"description", item.description},
                           {"created", item.created},
                           {"durationMs", item.durationMs},
                           {"listeners", item.listeners},
                           {"serial", item.serial},
                           {"song", SongJson::write(item.song)},
                           {"radio", item.radio},
                           {"radioId", item.radioId}});
        }
        return out;
    }

    json listing(const Podcasts::Listing& state) {
        return {{"radios", radios(state.radios)},
                {"more", state.more},
                {"loading", state.loading},
                {"problem", state.problem}};
    }

    template <class T, class Write>
    json paged(const Shelf::Paged<T>& state, Write write) {
        return {{"items", write(state.items)},
                {"total", state.total},
                {"more", state.more},
                {"loading", state.loading},
                {"problem", state.problem}};
    }

    const char* downloadState(Downloads::State state) {
        switch (state) {
            case Downloads::State::Queued: return "queued";
            case Downloads::State::Resolving: return "resolving";
            case Downloads::State::Running: return "running";
            case Downloads::State::Tagging: return "tagging";
            case Downloads::State::Done: return "done";
            case Downloads::State::Failed: return "failed";
            default: return "cancelled";
        }
    }
}

@implementation BMKit (Library)

#pragma mark Podcasts

+ (NSData*)podcastDiscover {
    const Podcasts::Discover& state = Podcasts::discover();
    json sections = json::array();
    for (const Podcasts::Section& section : state.sections) {
        sections.push_back({{"title", section.title}, {"radios", radios(section.radios)}});
    }
    json categories = json::array();
    for (const Podcasts::Category& category : state.categories) {
        categories.push_back({{"id", category.id}, {"name", category.name}});
    }
    return data({{"sections", sections},
                 {"categories", categories},
                 {"loading", state.loading},
                 {"loaded", state.loaded},
                 {"problem", state.problem}});
}

+ (void)refreshPodcasts {
    Podcasts::refreshDiscover();
}

+ (NSData*)podcastCategory:(int64_t)categoryId {
    return data(listing(Podcasts::category(categoryId)));
}

+ (void)morePodcastCategory:(int64_t)categoryId {
    Podcasts::moreCategory(categoryId);
}

+ (NSData*)subscribedPodcasts {
    return data(listing(Podcasts::subscribed()));
}

+ (void)moreSubscribedPodcasts {
    Podcasts::moreSubscribed();
}

+ (void)refreshSubscribedPodcasts {
    Podcasts::refreshSubscribed();
}

+ (NSData*)podcast:(int64_t)radioId {
    const Podcasts::Detail& detail = Podcasts::get(radioId);
    return data({{"radio", radio(detail.radio)},
                 {"programs", programs(detail.programs)},
                 {"total", detail.total},
                 {"more", detail.more},
                 {"loading", detail.loading},
                 {"loaded", detail.loaded},
                 {"listing", detail.listing},
                 {"problem", detail.problem},
                 {"listProblem", detail.listProblem}});
}

+ (void)openPodcast:(int64_t)radioId {
    Podcasts::open(radioId);
}

+ (void)morePrograms:(int64_t)radioId {
    Podcasts::morePrograms(radioId);
}

+ (void)subscribePodcast:(int64_t)radioId on:(BOOL)on {
    Podcasts::subscribe(radioId, on);
}

+ (void)playPodcast:(int64_t)radioId index:(NSInteger)index {
    if (index >= 0) {
        Podcasts::play(radioId, (size_t) index);
    }
}

+ (void)playProgram:(int64_t)programId {
    Podcasts::playProgram(programId);
}

+ (NSData*)voices {
    const Podcasts::Voices& state = Podcasts::voices();
    return data({{"items", programs(state.items)},
                 {"loading", state.loading},
                 {"loaded", state.loaded},
                 {"problem", state.problem}});
}

+ (void)playVoice:(NSInteger)index {
    if (index >= 0) {
        Podcasts::playVoice((size_t) index);
    }
}

#pragma mark Collection, cloud, downloads, local music

+ (NSData*)collectedAlbums {
    return data(paged(Shelf::albums(), albums));
}

+ (void)moreCollectedAlbums {
    Shelf::moreAlbums();
}

+ (NSData*)collectedArtists {
    return data(paged(Shelf::artists(), artists));
}

+ (void)moreCollectedArtists {
    Shelf::moreArtists();
}

+ (NSData*)collectedMvs {
    return data(paged(Shelf::mvs(), mvs));
}

+ (void)moreCollectedMvs {
    Shelf::moreMvs();
}

+ (void)refreshCollection {
    Shelf::refreshCollection();
}

+ (NSData*)cloud {
    const Shelf::Cloud& state = Shelf::cloud();
    json items = json::array();
    for (const Shelf::Stored& item : state.items) {
        items.push_back({{"song", SongJson::write(item.song)},
                         {"fileName", item.fileName},
                         {"size", item.size},
                         {"bitrate", item.bitrate},
                         {"added", item.added},
                         {"cloudId", item.cloudId}});
    }
    return data({{"items", items},
                 {"count", state.count},
                 {"used", state.used},
                 {"capacity", state.capacity},
                 {"uploading", state.uploading},
                 {"more", state.more},
                 {"loading", state.loading},
                 {"problem", state.problem}});
}

+ (void)moreCloud {
    Shelf::moreCloud();
}

+ (void)refreshCloud {
    Shelf::refreshCloud();
}

+ (void)uploadToCloud:(NSArray<NSString*>*)paths {
    std::vector<std::filesystem::path> files;
    for (NSString* path in paths) {
        files.emplace_back(text(path));
    }
    if (!files.empty()) {
        Shelf::upload(files);
    }
}

+ (void)removeFromCloud:(int64_t)cloudId {
    Shelf::remove(cloudId);
}

+ (NSData*)downloads {
    json tasks = json::array();
    for (const Downloads::Task& task : Downloads::tasks()) {
        tasks.push_back({{"id", task.id},
                         {"song", SongJson::write(task.song)},
                         {"state", downloadState(task.state)},
                         {"done", task.done},
                         {"total", task.total},
                         {"speed", task.speed},
                         {"quality", task.quality},
                         {"path", task.path},
                         {"error", task.error},
                         {"finished", task.finished}});
    }
    return data({{"tasks", tasks},
                 {"speed", Downloads::speed()},
                 {"naming", (int) Downloads::naming()},
                 {"grouping", (int) Downloads::grouping()},
                 {"folder", Downloads::folder().string()}});
}

+ (void)download:(NSData*)list {
    std::vector<MusicSearch::Song> items = songsFrom(list);
    std::erase_if(items, [](const MusicSearch::Song& song) { return song.id <= 0; });
    if (!items.empty()) {
        Downloads::add(items);
    }
}

+ (void)cancelDownload:(uint64_t)taskId {
    Downloads::cancel(taskId);
}

+ (void)retryDownload:(uint64_t)taskId {
    Downloads::retry(taskId);
}

+ (void)removeDownload:(uint64_t)taskId {
    Downloads::remove(taskId);
}

+ (void)clearFinishedDownloads {
    Downloads::clearFinished();
}

+ (BOOL)downloaded:(int64_t)songId {
    return Downloads::downloaded(songId);
}

+ (void)setDownloadNaming:(NSInteger)naming {
    if (naming >= 0 && naming <= 2) {
        Downloads::setNaming((Downloads::Naming) naming);
    }
}

+ (void)setDownloadGrouping:(NSInteger)grouping {
    if (grouping >= 0 && grouping <= 2) {
        Downloads::setGrouping((Downloads::Grouping) grouping);
    }
}

+ (NSData*)localMusic {
    const std::vector<MusicSearch::Song>& list = LocalMusic::songs();
    return data({{"songs", songs(list)},
                 {"sizes", LocalMusic::sizes()},
                 {"scanning", LocalMusic::scanning()},
                 {"scanned", LocalMusic::scanned()},
                 {"found", LocalMusic::found()},
                 {"revision", LocalMusic::revision()}});
}

+ (void)refreshLocalMusic {
    LocalMusic::refresh();
}

+ (NSString*)musicFolder {
    std::error_code error;
    std::filesystem::path folder = Platform::musicFolder();
    std::filesystem::create_directories(folder, error);
    return [NSString stringWithUTF8String:folder.string().c_str()];
}

@end
