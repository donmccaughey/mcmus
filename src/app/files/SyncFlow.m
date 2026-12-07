#import "SyncFlow.h"

#import "FileShareFinder.h"
#import "FileShareList.h"


static NSTimeInterval const FindTimeout = 3;


@implementation SyncFlow {
    MusicLibraryStore *_store;
    dispatch_queue_serial_t _serialQueue;
    id<Clock> _clock;
    id<DNS> _dns;
    SyncStarter _syncStarter;
    FileShareFinder *_Nullable _fileShareFinder;
    id _Nullable _fileSyncing;
}


+ (NSNotificationName)didChangeNotification;
{
    return @"SyncFlowDidChangeNotification";
}


- (instancetype)initWithStore:(MusicLibraryStore *)store
                  serialQueue:(dispatch_queue_serial_t)serialQueue
                        clock:(id<Clock>)clock
                          dns:(id<DNS>)dns
                  syncStarter:(SyncStarter)syncStarter;
{
    self = [super init];
    if (!self) return nil;

    _store = store;
    _serialQueue = serialQueue;
    _clock = clock;
    _dns = dns;
    _syncStarter = [syncStarter copy];
    _fileShares = @[];

    return self;
}


- (void)findFileShares;
{
    if (_phase != SyncPhaseIdle) return;

    _fileShares = @[];
    _selectedFileShare = nil;
    _modifiedTracksSubtotal = 0;
    _modifiedTracksTotal = 0;
    _fileShareFinder =
        [[FileShareFinder alloc] initWithTimeout:FindTimeout
                                     serialQueue:_serialQueue
                                        delegate:self
                                   delegateQueue:dispatch_get_main_queue()
                                             dns:_dns
                                           clock:_clock];
    [_fileShareFinder start];
    [self enter:SyncPhaseFinding];
}


- (void)syncWithFileShare:(FileShare *)fileShare;
{
    if (_phase != SyncPhaseChoosingShare) return;

    _selectedFileShare = fileShare;
    _fileSyncing = _syncStarter(fileShare, self);
    [self enter:_fileSyncing ? SyncPhaseSyncing : SyncPhaseSyncFailed];
}


- (void)dismiss;
{
    switch (_phase) {
    case SyncPhaseFindingFailed:
    case SyncPhaseNoSharesFound:
    case SyncPhaseChoosingShare: [self enter:SyncPhaseIdle]; break;
    case SyncPhaseSyncFailed: [self reloadLibrary]; break;
    case SyncPhaseIdle:
    case SyncPhaseFinding:
    case SyncPhaseSyncing:
    case SyncPhaseReloading: break;
    }
}


- (void)reloadLibrary;
{
    _fileSyncing = nil;
    [self enter:SyncPhaseReloading];
    __weak typeof(self) weakSelf = self;
    [_store
        loadInBackgroundWithCompletion:^{ [weakSelf enter:SyncPhaseIdle]; }];
}


- (void)enter:(SyncPhase)phase;
{
    _phase = phase;
    [self postDidChange];
}


- (void)postDidChange;
{
    [NSNotificationCenter.defaultCenter
        postNotificationName:SyncFlow.didChangeNotification
                      object:self];
}


// A failed sync keeps downloading its other tarballs and reports each
// further failure, so reports from any sync but the current one are dropped.
- (BOOL)isSyncingWith:(FileSyncing *)fileSyncing;
{
    return _phase == SyncPhaseSyncing && (id)fileSyncing == _fileSyncing;
}


#pragma mark FileShareFinderDelegate


- (void)didFindFileShares:(NSArray<FileShare *> *)fileShares;
{
    if (_phase != SyncPhaseFinding) return;

    _fileShareFinder = nil;
    _fileShares = FileSharesIgnoringInterface(fileShares);
    [self enter:_fileShares.count ? SyncPhaseChoosingShare
                                  : SyncPhaseNoSharesFound];
}


- (void)didFailToBrowseWithError:(NSError *)error;
{
    if (_phase != SyncPhaseFinding) return;

    NSLog(@"finding file shares failed: %@", error);
    _fileShareFinder = nil;
    [self enter:SyncPhaseFindingFailed];
}


#pragma mark FileSyncingDelegate


- (void)fileSyncing:(FileSyncing *)fileSyncing
    didSyncSubtotal:(NSUInteger)subtotal
      ofTotalTracks:(NSUInteger)total;
{
    if (![self isSyncingWith:fileSyncing]) return;

    _modifiedTracksSubtotal = subtotal;
    _modifiedTracksTotal = total;
    [self postDidChange];
}


- (void)fileSyncing:(FileSyncing *)fileSyncing didSyncTracks:(NSUInteger)total;
{
    if (![self isSyncingWith:fileSyncing]) return;

    [self reloadLibrary];
}


- (void)fileSyncing:(FileSyncing *)fileSyncing
    didFailWithError:(NSError *)error;
{
    if (![self isSyncingWith:fileSyncing]) return;

    NSLog(@"syncing files failed: %@", error);
    [self enter:SyncPhaseSyncFailed];
}


- (void)fileSyncing:(FileSyncing *)fileSyncing willSyncTracks:(NSUInteger)total;
{
}


- (void)fileSyncing:(FileSyncing *)fileSyncing
    didResolveFileShare:(FileShare *)fileShare
                  toURL:(NSURL *)url;
{
}


- (void)fileSyncing:(FileSyncing *)fileSyncing
     didGetManifest:(Manifest *)manifest;
{
}


@end
