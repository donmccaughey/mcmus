#import <XCTest/XCTest.h>

#import "ClockFake.h"
#import "DNSFake.h"
#import "FileShare.h"
#import "FileSystemFake.h"
#import "MusicLibraryStore.h"
#import "NotificationCounter.h"
#import "PreferencesFake.h"
#import "SyncFlow.h"


static NSError *someError(void)
{
    return [NSError errorWithDomain:@"SomeError" code:1 userInfo:nil];
}


@interface SyncFlowTests : XCTestCase
@end


@implementation SyncFlowTests {
    dispatch_queue_serial_t _serialQueue;
    DNSFake *_dns;
    ClockFake *_clock;
    MusicLibraryStore *_store;
    NotificationCounter *_changes;
    NotificationCounter *_libraryLoads;
    NSMutableArray<FileShare *> *_startedFileShares;
    FileSyncing *_Nullable _fileSyncing;
    SyncFlow *_syncFlow;
}


- (void)setUp;
{
    [super setUp];
    self.continueAfterFailure = NO;
    _serialQueue = (dispatch_queue_serial_t)dispatch_queue_create(
        "SyncFlowTests serial", DISPATCH_QUEUE_SERIAL_WITH_AUTORELEASE_POOL
    );
    _dns = [DNSFake new];
    _clock = [ClockFake new];
    _store =
        [[MusicLibraryStore alloc] initWithFileSystem:[FileSystemFake new]
                                          preferences:[PreferencesFake new]];
    _startedFileShares = [NSMutableArray new];
    // The flow only compares the syncing object's identity, so any object
    // stands in for a FileSyncing, which would open a background URL session.
    _fileSyncing = (FileSyncing *)[NSObject new];

    __weak typeof(self) weakSelf = self;
    _syncFlow = [[SyncFlow alloc]
        initWithStore:_store
          serialQueue:_serialQueue
                clock:_clock
                  dns:_dns
          syncStarter:^id(FileShare *fileShare, id<FileSyncingDelegate> d) {
              typeof(self) self = weakSelf;
              [self->_startedFileShares addObject:fileShare];
              return self->_fileSyncing;
          }];
    _changes =
        [[NotificationCounter alloc] initWithName:SyncFlow.didChangeNotification
                                           object:_syncFlow];
    _libraryLoads = [[NotificationCounter alloc]
        initWithName:MusicLibraryStore.libraryDidChangeNotification
              object:_store];
}


// The finder works on the serial queue and reports to the flow on the main
// queue, so each step runs there and then waits for the main queue to empty.
- (void)onSerialQueue:(void (^)(void))block;
{
    dispatch_sync(_serialQueue, block);
    XCTestExpectation *mainQueueEmptied =
        [self expectationWithDescription:@"main queue emptied"];
    dispatch_async(dispatch_get_main_queue(), ^{ [mainQueueEmptied fulfill]; });
    [self waitForExpectations:@[mainQueueEmptied] timeout:5];
}


- (void)find;
{
    [_syncFlow findFileShares];
    [self onSerialQueue:^{}];
}


- (void)add:(char const *)serviceName onInterface:(uint32_t)interfaceIndex;
{
    DNSBrowseFake *browse = _dns.browse;
    [self onSerialQueue:^{
        [browse addServiceName:serviceName
                interfaceIndex:interfaceIndex
                       regtype:"_mcmus._tcp."
                   replyDomain:"local."];
    }];
}


- (void)timeOut;
{
    ClockFake *clock = _clock;
    [self onSerialQueue:^{ [clock advance:3]; }];
}


- (void)startSyncing;
{
    [self find];
    [self add:"Studio" onInterface:4];
    [self timeOut];
    [_syncFlow syncWithFileShare:_syncFlow.fileShares[0]];
}


- (void)waitForIdle;
{
    SyncFlow *syncFlow = _syncFlow;
    XCTNSNotificationExpectation *becameIdle =
        [[XCTNSNotificationExpectation alloc]
            initWithName:SyncFlow.didChangeNotification
                  object:syncFlow];
    becameIdle.handler = ^BOOL(NSNotification *notification) {
        return syncFlow.phase == SyncPhaseIdle;
    };
    [self waitForExpectations:@[becameIdle] timeout:5];
}


- (void)testStartsIdle;
{
    XCTAssertEqual(_syncFlow.phase, SyncPhaseIdle);
}


- (void)testFindingBrowsesForFileShares;
{
    [self find];

    XCTAssertEqual(_syncFlow.phase, SyncPhaseFinding);
    XCTAssertEqualObjects(_dns.browse.regtype, @"_mcmus._tcp");
    XCTAssertEqual(_changes.count, 1UL);
}


- (void)testFindingNoFileSharesReportsNoSharesFound;
{
    [self find];
    [self timeOut];

    XCTAssertEqual(_syncFlow.phase, SyncPhaseNoSharesFound);
}


- (void)testDismissingNoSharesFoundReturnsToIdle;
{
    [self find];
    [self timeOut];

    [_syncFlow dismiss];

    XCTAssertEqual(_syncFlow.phase, SyncPhaseIdle);
    XCTAssertEqual(_libraryLoads.count, 0UL);
}


- (void)testBrowseFailureReportsFindingFailed;
{
    [self find];
    DNSBrowseFake *browse = _dns.browse;
    [self
        onSerialQueue:^{ [browse failWithErrorCode:kDNSServiceErr_Unknown]; }];

    XCTAssertEqual(_syncFlow.phase, SyncPhaseFindingFailed);

    [_syncFlow dismiss];

    XCTAssertEqual(_syncFlow.phase, SyncPhaseIdle);
}


- (void)testFoundFileSharesAreOfferedOncePerServer;
{
    [self find];
    [self add:"Studio" onInterface:4];
    [self add:"Studio" onInterface:7];
    [self add:"Laptop" onInterface:4];
    [self timeOut];

    XCTAssertEqual(_syncFlow.phase, SyncPhaseChoosingShare);
    NSArray<NSString *> *names =
        [_syncFlow.fileShares valueForKey:@"serviceName"];
    XCTAssertEqualObjects(
        [NSSet setWithArray:names],
        ([NSSet setWithArray:@[@"Studio", @"Laptop"]])
    );
    XCTAssertEqual(names.count, 2UL);
}


- (void)testCancellingTheChoiceReturnsToIdle;
{
    [self find];
    [self add:"Studio" onInterface:4];
    [self timeOut];

    [_syncFlow dismiss];

    XCTAssertEqual(_syncFlow.phase, SyncPhaseIdle);
    XCTAssertEqual(_startedFileShares.count, 0UL);
}


- (void)testChoosingFileShareStartsSyncingWithIt;
{
    [self startSyncing];

    XCTAssertEqual(_syncFlow.phase, SyncPhaseSyncing);
    XCTAssertEqualObjects(_syncFlow.selectedFileShare.serviceName, @"Studio");
    XCTAssertEqualObjects(_startedFileShares, @[_syncFlow.selectedFileShare]);
    XCTAssertEqual(_syncFlow.modifiedTracksTotal, 0UL);
}


- (void)testSyncThatCannotStartFails;
{
    _fileSyncing = nil;

    [self startSyncing];

    XCTAssertEqual(_syncFlow.phase, SyncPhaseSyncFailed);
}


- (void)testProgressUpdatesTrackCounts;
{
    [self startSyncing];
    NSUInteger changesBefore = _changes.count;

    [_syncFlow fileSyncing:_fileSyncing didSyncSubtotal:3 ofTotalTracks:8];

    XCTAssertEqual(_syncFlow.modifiedTracksSubtotal, 3UL);
    XCTAssertEqual(_syncFlow.modifiedTracksTotal, 8UL);
    XCTAssertEqual(_changes.count, changesBefore + 1);
}


- (void)testFinishedSyncReloadsLibraryThenReturnsToIdle;
{
    [self startSyncing];

    [_syncFlow fileSyncing:_fileSyncing didSyncTracks:8];

    XCTAssertEqual(_syncFlow.phase, SyncPhaseReloading);
    [self waitForIdle];
    XCTAssertEqual(_libraryLoads.count, 1UL);
}


- (void)testSyncFailureReportsSyncFailed;
{
    [self startSyncing];

    [_syncFlow fileSyncing:_fileSyncing didFailWithError:someError()];

    XCTAssertEqual(_syncFlow.phase, SyncPhaseSyncFailed);
}


- (void)testReportsAfterSyncFailureAreIgnored;
{
    [self startSyncing];
    [_syncFlow fileSyncing:_fileSyncing didFailWithError:someError()];
    NSUInteger changesBefore = _changes.count;

    [_syncFlow fileSyncing:_fileSyncing didFailWithError:someError()];
    [_syncFlow fileSyncing:_fileSyncing didSyncSubtotal:5 ofTotalTracks:8];
    [_syncFlow fileSyncing:_fileSyncing didSyncTracks:8];

    XCTAssertEqual(_syncFlow.phase, SyncPhaseSyncFailed);
    XCTAssertEqual(_syncFlow.modifiedTracksSubtotal, 0UL);
    XCTAssertEqual(_changes.count, changesBefore);
}


- (void)testDismissingSyncFailureReloadsLibraryThenReturnsToIdle;
{
    [self startSyncing];
    [_syncFlow fileSyncing:_fileSyncing didFailWithError:someError()];

    [_syncFlow dismiss];

    XCTAssertEqual(_syncFlow.phase, SyncPhaseReloading);
    [self waitForIdle];
    XCTAssertEqual(_libraryLoads.count, 1UL);
}


- (void)testReportsFromAnEarlierSyncAreIgnored;
{
    [self startSyncing];
    FileSyncing *earlier = _fileSyncing;
    [_syncFlow fileSyncing:earlier didFailWithError:someError()];
    [_syncFlow dismiss];
    [self waitForIdle];
    _fileSyncing = (FileSyncing *)[NSObject new];
    [self startSyncing];

    [_syncFlow fileSyncing:earlier didSyncSubtotal:5 ofTotalTracks:8];
    [_syncFlow fileSyncing:earlier didFailWithError:someError()];

    XCTAssertEqual(_syncFlow.phase, SyncPhaseSyncing);
    XCTAssertEqual(_syncFlow.modifiedTracksTotal, 0UL);
}


- (void)testFindingAgainWhileBusyDoesNothing;
{
    [self find];
    DNSBrowseFake *browse = _dns.browse;

    [self find];

    XCTAssertEqual(_dns.browse, browse);
    XCTAssertEqual(_changes.count, 1UL);
}


@end
