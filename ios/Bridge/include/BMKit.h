#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, BMSearchKind) {
    BMSearchKindSongs = 0,
    BMSearchKindPlaylists,
    BMSearchKindPodcasts,
    BMSearchKindAlbums,
    BMSearchKindArtists,
    BMSearchKindMvs,
    BMSearchKindUsers,
    BMSearchKindLyrics,
    BMSearchKindVoices,
};

typedef NS_ENUM(NSInteger, BMCommentKind) {
    BMCommentKindSong = 0,
    BMCommentKindPlaylist,
    BMCommentKindAlbum,
    BMCommentKindEvent,
    BMCommentKindMv,
};

NS_SWIFT_UI_ACTOR
@interface BMKit : NSObject

- (instancetype)init NS_UNAVAILABLE;

#pragma mark Lifecycle

+ (void)start;
+ (BOOL)started;
+ (void)poll;
+ (void)persist;
+ (void)stop;
+ (NSString *)version;
+ (NSString *)dataDirectory;

#pragma mark Snapshots

+ (NSData *)account;
+ (NSData *)login;
+ (NSData *)home;
+ (NSData *)daily;
+ (NSData *)radar;
+ (NSData *)charts;
+ (NSData *)plaza:(NSString *)category;
+ (NSData *)latestAlbums:(NSString *)area;
+ (NSData *)library;
+ (NSData *)playlist:(int64_t)playlistId;
+ (NSData *)album:(int64_t)albumId;
+ (NSData *)artist:(int64_t)artistId;
+ (NSData *)artistAlbums:(int64_t)artistId;
+ (NSData *)searchHot;
+ (NSData *)searchSuggest;
+ (NSData *)searchListing:(BMSearchKind)kind;
+ (NSData *)player;
+ (NSData *)queue;
+ (NSData *)settings;
+ (NSData *)lyrics;
+ (NSData *)comments:(BMCommentKind)kind target:(int64_t)target;
+ (NSData *)recent;
+ (NSData *)songInfo:(int64_t)songId;

+ (double)position;
+ (double)duration;
+ (BOOL)playing;
+ (NSUInteger)lyricsRevision;
+ (BOOL)likes:(int64_t)songId;
+ (BOOL)signedIn;

#pragma mark Account

+ (void)sendSms:(NSString *)phone;
+ (void)loginWithPhone:(NSString *)phone password:(NSString *)password;
+ (void)loginWithPhone:(NSString *)phone captcha:(NSString *)captcha;
+ (void)loginWithEmail:(NSString *)email password:(NSString *)password;
+ (void)clearLoginProblem;
+ (void)signOut;

#pragma mark Catalogue

+ (void)refreshHome;
+ (void)refreshCharts;
+ (void)morePlaza:(NSString *)category;
+ (void)moreLatestAlbums:(NSString *)area;
+ (void)refreshLibrary;
+ (void)like:(int64_t)songId on:(BOOL)on;
+ (void)subscribePlaylist:(int64_t)playlistId name:(NSString *)name cover:(NSString *)cover on:(BOOL)on;
+ (BOOL)ownsPlaylist:(int64_t)playlistId;
+ (BOOL)subscribesPlaylist:(int64_t)playlistId;
+ (void)createPlaylist:(NSString *)name secret:(BOOL)secret;
+ (void)deletePlaylist:(int64_t)playlistId;
+ (void)addSongs:(NSArray<NSNumber *> *)songIds toPlaylist:(int64_t)playlistId;
+ (void)removeSongs:(NSArray<NSNumber *> *)songIds fromPlaylist:(int64_t)playlistId;
+ (void)openPlaylist:(int64_t)playlistId;
+ (void)morePlaylist:(int64_t)playlistId;
+ (void)openAlbum:(int64_t)albumId;
+ (void)subscribeAlbum:(int64_t)albumId on:(BOOL)on;
+ (void)openArtist:(int64_t)artistId;
+ (void)moreArtistAlbums:(int64_t)artistId;
+ (void)followArtist:(int64_t)artistId on:(BOOL)on;
+ (void)refreshRecent;
+ (void)reloadSongInfo:(int64_t)songId;

#pragma mark Search

+ (void)suggest:(NSString *)text;
+ (void)search:(NSString *)text;
+ (void)loadSearch:(BMSearchKind)kind;
+ (void)moreSearch:(BMSearchKind)kind;
+ (void)retrySearch:(BMSearchKind)kind;
+ (void)clearSearch;

#pragma mark Comments

+ (void)moreComments:(BMCommentKind)kind target:(int64_t)target;
+ (void)likeComment:(int64_t)commentId kind:(BMCommentKind)kind target:(int64_t)target on:(BOOL)on;
+ (void)postComment:(NSString *)content kind:(BMCommentKind)kind target:(int64_t)target replyTo:(int64_t)replyTo;

#pragma mark Player

+ (void)play:(NSData *)songs index:(NSInteger)index;
+ (void)playNext:(NSData *)songs;
+ (void)jump:(NSInteger)index;
+ (void)removeFromQueue:(NSInteger)index NS_SWIFT_NAME(removeFromQueue(_:));
+ (void)clearQueue;
+ (void)toggle;
+ (void)pause;
+ (void)resume;
+ (void)next;
+ (void)previous;
+ (void)seek:(double)seconds;
+ (void)roam;
+ (void)dislike;
+ (void)setMode:(NSInteger)mode;
+ (void)setQuality:(NSInteger)quality;
+ (void)setVolume:(float)volume;
+ (void)setSpeed:(double)speed;
+ (void)setUnblock:(BOOL)on;
+ (void)setFade:(BOOL)on;
+ (void)setAutomix:(BOOL)on;
+ (void)setVolumeBalance:(BOOL)on;
+ (void)setPreviousRestarts:(BOOL)on;
+ (void)setLyricScript:(NSInteger)script;
+ (void)setLyricPriority:(NSInteger)priority;
+ (void)setRoamTaste:(NSInteger)taste;
+ (void)setDownloadQuality:(NSInteger)quality;
+ (void)reloadLyrics;
+ (void)retryLyrics;

@end

@interface BMKit (Appearance)

+ (NSData *)iconFont;
+ (NSData *)themes;
+ (NSString *)theme;
+ (void)setTheme:(NSString *)theme;
+ (NSString *)accent;
+ (void)setAccent:(NSString *)hex;
+ (BOOL)flag:(NSString *)key fallback:(BOOL)fallback;
+ (void)setFlag:(NSString *)key on:(BOOL)on;
+ (NSString *)text:(NSString *)key fallback:(NSString *)fallback;
+ (void)setText:(NSString *)key value:(NSString *)value;

+ (NSData *)takeNotices;

@end

@interface BMKit (Motion)

+ (NSArray<NSNumber *> *)pulse;
+ (double)pitchFrom:(double)from to:(double)to;
+ (double)pitchReach;
+ (NSString *)lyricMode;
+ (void)setLyricMode:(NSString *)mode;

@end

@interface BMKit (Library)

#pragma mark Podcasts

+ (NSData *)podcastDiscover;
+ (void)refreshPodcasts;
+ (NSData *)podcastCategory:(int64_t)categoryId;
+ (void)morePodcastCategory:(int64_t)categoryId;
+ (NSData *)subscribedPodcasts;
+ (void)moreSubscribedPodcasts;
+ (void)refreshSubscribedPodcasts;
+ (NSData *)podcast:(int64_t)radioId;
+ (void)openPodcast:(int64_t)radioId;
+ (void)morePrograms:(int64_t)radioId;
+ (void)subscribePodcast:(int64_t)radioId on:(BOOL)on;
+ (void)playPodcast:(int64_t)radioId index:(NSInteger)index;
+ (void)playProgram:(int64_t)programId;
+ (NSData *)voices;
+ (void)playVoice:(NSInteger)index;

#pragma mark Collection, cloud, downloads, local music

+ (NSData *)collectedAlbums;
+ (void)moreCollectedAlbums;
+ (NSData *)collectedArtists;
+ (void)moreCollectedArtists;
+ (NSData *)collectedMvs;
+ (void)moreCollectedMvs;
+ (void)refreshCollection;
+ (NSData *)cloud;
+ (void)moreCloud;
+ (void)refreshCloud;
+ (void)uploadToCloud:(NSArray<NSString *> *)paths;
+ (void)removeFromCloud:(int64_t)cloudId;
+ (NSData *)downloads;
+ (void)download:(NSData *)songs;
+ (void)cancelDownload:(uint64_t)taskId;
+ (void)retryDownload:(uint64_t)taskId;
+ (void)removeDownload:(uint64_t)taskId;
+ (void)clearFinishedDownloads;
+ (BOOL)downloaded:(int64_t)songId;
+ (void)setDownloadNaming:(NSInteger)naming;
+ (void)setDownloadGrouping:(NSInteger)grouping;
+ (NSData *)localMusic;
+ (void)refreshLocalMusic;
+ (NSString *)musicFolder;

@end

@interface BMKit (Social)

#pragma mark Follow feed

+ (NSData *)events;
+ (void)moreEvents;
+ (void)refreshEvents;
+ (void)likeEvent:(int64_t)eventId on:(BOOL)on;
+ (void)publishEvent:(NSString *)message song:(int64_t)songId;

#pragma mark Messages

+ (NSData *)inbox;
+ (void)refreshInbox;
+ (void)moreInbox;
+ (NSData *)messageThread:(int64_t)userId;
+ (void)openThread:(int64_t)userId nickname:(NSString *)nickname avatar:(NSString *)avatar;
+ (void)olderMessages:(int64_t)userId;
+ (void)sendMessage:(NSString *)text to:(int64_t)userId;
+ (NSData *)notices:(NSInteger)box;
+ (void)refreshNotices:(NSInteger)box;
+ (void)moreNotices:(NSInteger)box;
+ (NSData *)messageCounts;
+ (void)setViewingMessages:(int64_t)userId;

#pragma mark Users and account

+ (NSData *)user:(int64_t)userId;
+ (void)openUser:(int64_t)userId;
+ (NSData *)userPlaylists:(int64_t)userId;
+ (void)moreUserPlaylists:(int64_t)userId;
+ (NSData *)userFollows:(int64_t)userId;
+ (void)moreUserFollows:(int64_t)userId;
+ (NSData *)userFans:(int64_t)userId;
+ (void)moreUserFans:(int64_t)userId;
+ (void)followUser:(int64_t)userId on:(BOOL)on;
+ (NSData *)userRecord:(int64_t)userId week:(BOOL)week;
+ (void)reloadUserRecord:(int64_t)userId week:(BOOL)week;
+ (NSData *)checkin;
+ (void)refreshCheckin:(BOOL)force;
+ (void)checkinSign;
+ (void)checkinMusicSign;
+ (void)setAutoCheckin:(BOOL)on;
+ (void)refreshMembership;
+ (NSData *)regions;
+ (BOOL)savingProfile;
+ (void)saveProfileNickname:(NSString *)nickname signature:(NSString *)signature gender:(NSInteger)gender
                   birthday:(int64_t)birthday province:(NSInteger)province city:(NSInteger)city;

#pragma mark MV

+ (NSData *)mv:(int64_t)mvId;
+ (void)openMv:(int64_t)mvId resolution:(NSInteger)resolution;
+ (void)subscribeMv:(int64_t)mvId on:(BOOL)on;

#pragma mark Recognize, listen together, share, links

+ (NSData *)recognizer;
+ (void)startRecognizer;
+ (void)stopRecognizer;
+ (void)startRecognizerFed;
+ (void)feedRecognizer:(NSData *)samples;
+ (void)streamOfSong:(int64_t)songId done:(void (^)(NSString *url))done;
+ (NSData *)together;
+ (void)createRoom;
+ (void)joinRoom:(NSString *)text;
+ (BOOL)recognizesRoom:(NSString *)text;
+ (void)leaveRoom;
+ (void)loadTogetherFriends;
+ (void)inviteToRoom:(int64_t)userId;
+ (NSData *)shareContacts;
+ (void)moreShareContacts;
+ (void)refreshShareContacts;
+ (void)share:(NSInteger)kind target:(int64_t)target to:(NSArray<NSNumber *> *)users note:(NSString *)note;
+ (void)resolveLink:(NSString *)text;
+ (NSData *)resolvedLink;

#pragma mark Comment floors

+ (NSData *)floor:(BMCommentKind)kind target:(int64_t)target parent:(int64_t)parent;
+ (void)toggleFloor:(BMCommentKind)kind target:(int64_t)target parent:(int64_t)parent;
+ (void)moreFloor:(BMCommentKind)kind target:(int64_t)target parent:(int64_t)parent;
+ (void)removeComment:(int64_t)commentId kind:(BMCommentKind)kind target:(int64_t)target parent:(int64_t)parent;
+ (void)replyComment:(NSString *)content kind:(BMCommentKind)kind target:(int64_t)target replyTo:(int64_t)replyTo
              parent:(int64_t)parent;
+ (NSData *)emoticons;

@end

NS_ASSUME_NONNULL_END
