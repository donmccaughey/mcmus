#import "AppDelegate-iOS.h"

#if TARGET_OS_IOS
#include "AudioReal.h"
#include "ClockReal.h"
#include "DNSReal.h"
#include "DemoMode.h"
#include "FileSyncing.h"
#include "FileSystemReal.h"
#include "NowPlayingReal.h"
#include "PreferencesReal.h"


static dispatch_queue_serial_t makeSyncQueue(void)
{
    return (dispatch_queue_serial_t)dispatch_queue_create(
        "cc.donm.mcmus.sync", DISPATCH_QUEUE_SERIAL_WITH_AUTORELEASE_POOL
    );
}


@implementation AppDelegate {
    id<Audio> _audio;
    id<Clock> _clock;
    id<DNS> _dns;
    id<FileSystem> _fileSystem;
    id<NowPlaying> _nowPlaying;
    id<Preferences> _preferences;
    dispatch_queue_serial_t _syncQueue;
}

+ (AppDelegate *)shared
{
    return (AppDelegate *)UIApplication.sharedApplication.delegate;
}

- (instancetype)init;
{
    self = [super init];
    if (!self) return nil;

    _audio = [AudioReal new];
    _clock = [ClockReal new];
    _dns = [DNSReal new];
    _fileSystem = [FileSystemReal new];
    if (isDemoMode()) {
        _audio = demoAudioWrapping(_audio);
        _fileSystem = demoFileSystemWrapping(_fileSystem);
    }
    _nowPlaying = [NowPlayingReal new];
    _preferences = [PreferencesReal new];

    _store = [[MusicLibraryStore alloc] initWithFileSystem:_fileSystem
                                               preferences:_preferences];
    _player = [[Player alloc] initWithAudio:_audio nowPlaying:_nowPlaying];
    _syncQueue = makeSyncQueue();
    _syncFlow = [[SyncFlow alloc] initWithStore:_store
                                    serialQueue:_syncQueue
                                          clock:_clock
                                            dns:_dns
                                    syncStarter:[self makeSyncStarter]];

    return self;
}

- (SyncStarter)makeSyncStarter;
{
    MusicLibraryStore *store = _store;
    id<Clock> clock = _clock;
    id<DNS> dns = _dns;
    id<FileSystem> fileSystem = _fileSystem;
    dispatch_queue_serial_t syncQueue = _syncQueue;
    // A URL session retains its delegate until it is invalidated, and a
    // FileSyncing only invalidates its session when deallocated, so each
    // FileSyncing leaks. One FileSyncing does every sync of this launch.
    __block FileSyncing *fileSyncing;
    return ^id(FileShare *fileShare, id<FileSyncingDelegate> delegate) {
        if (fileSyncing) {
            [fileSyncing syncWithFileShare:fileShare];
            return fileSyncing;
        }

        NSURL *musicDir = store.musicRootDirectory.url;
        NSURL *workingDir =
            [fileSystem getApplicationSupportDirectoryURLAndReturnError:NULL];
        if (!musicDir || !workingDir) return nil;

        fileSyncing = [[FileSyncing alloc]
            initWithMusicDir:musicDir
                  workingDir:workingDir
                manifestPath:[workingDir
                                 URLByAppendingPathComponent:@"manifest.csv"]
                  clientName:UIDevice.currentDevice.name
                 serialQueue:syncQueue
                    delegate:delegate
               delegateQueue:dispatch_get_main_queue()
                       clock:clock
                         dns:dns
                  fileSystem:fileSystem];
        [fileSyncing syncWithFileShare:fileShare];
        return fileSyncing;
    };
}

- (BOOL)application:(UIApplication *)application
    didFinishLaunchingWithOptions:
        (nullable NSDictionary<UIApplicationLaunchOptionsKey, id> *)
            launchOptions
{
    [_store loadInBackground];
    return YES;
}


@end
#endif
