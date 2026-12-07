#import <Foundation/Foundation.h>

#import "Clock.h"
#import "DNS.h"
#import "FileShare.h"
#import "FileShareFinderDelegate.h"
#import "FileSyncingDelegate.h"
#import "MusicLibraryStore.h"


NS_ASSUME_NONNULL_BEGIN


typedef NS_ENUM(NSInteger, SyncPhase) {
    SyncPhaseIdle,
    SyncPhaseFinding,
    SyncPhaseFindingFailed,
    SyncPhaseNoSharesFound,
    SyncPhaseChoosingShare,
    SyncPhaseSyncing,
    SyncPhaseSyncFailed,
    SyncPhaseReloading,
};


// Starts syncing with the file share and returns the object doing the
// syncing, which the flow keeps alive until the sync ends, or nil when
// syncing cannot start. The delegate is called on the main queue.
typedef id _Nullable (^SyncStarter)(
    FileShare *fileShare, id<FileSyncingDelegate> delegate
);


// Used on the main thread only.
@interface SyncFlow : NSObject <FileShareFinderDelegate, FileSyncingDelegate>

@property (class, nonatomic, readonly) NSNotificationName didChangeNotification;

@property (nonatomic, readonly) SyncPhase phase;
@property (nonatomic, readonly, copy) NSArray<FileShare *> *fileShares;
@property (nonatomic, readonly, nullable) FileShare *selectedFileShare;
@property (nonatomic, readonly) NSUInteger modifiedTracksSubtotal;
// Zero until the first progress report of a sync.
@property (nonatomic, readonly) NSUInteger modifiedTracksTotal;

- (instancetype)initWithStore:(MusicLibraryStore *)store
                  serialQueue:(dispatch_queue_serial_t)serialQueue
                        clock:(id<Clock>)clock
                          dns:(id<DNS>)dns
                  syncStarter:(SyncStarter)syncStarter
    NS_DESIGNATED_INITIALIZER;

- (instancetype)init NS_UNAVAILABLE;

- (void)findFileShares;

- (void)syncWithFileShare:(FileShare *)fileShare;

// Leaves a failed or cancelled find, or a failed sync, which reloads the
// music library first as some tracks may have synced.
- (void)dismiss;

@end


NS_ASSUME_NONNULL_END
