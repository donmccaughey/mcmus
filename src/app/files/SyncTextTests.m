#import <XCTest/XCTest.h>

#import "SyncText.h"


@interface SyncTextTests : XCTestCase
@end


@implementation SyncTextTests


- (void)testConfirmsStoppingAndClearingWhilePlaying;
{
    XCTAssertEqual(SyncConfirmationFor(YES, NO), SyncConfirmationStopAndClear);
}


- (void)testConfirmsClearingWhileStoppedWithQueuedTracks;
{
    XCTAssertEqual(SyncConfirmationFor(NO, NO), SyncConfirmationClear);
}


- (void)testConfirmsNothingWhileQueueIsEmpty;
{
    XCTAssertEqual(SyncConfirmationFor(NO, YES), SyncConfirmationNone);
}


- (void)testPercentRoundsToNearestWholePercent;
{
    XCTAssertEqual(SyncedPercent(1, 3), 33UL);
    XCTAssertEqual(SyncedPercent(2, 3), 67UL);
    XCTAssertEqual(SyncedPercent(1, 200), 1UL);
    XCTAssertEqual(SyncedPercent(1, 201), 0UL);
}


- (void)testPercentCoversWholeRange;
{
    XCTAssertEqual(SyncedPercent(0, 8), 0UL);
    XCTAssertEqual(SyncedPercent(8, 8), 100UL);
}


- (void)testPercentIsZeroWithoutTracksToSync;
{
    XCTAssertEqual(SyncedPercent(0, 0), 0UL);
}


- (void)testSyncingDescriptionNamesFileShare;
{
    XCTAssertEqualObjects(
        SyncingDescription(@"Studio"), @"Syncing files from Studio."
    );
}


- (void)testSyncedDescriptionShowsPercentAndFileShare;
{
    XCTAssertEqualObjects(
        SyncedDescription(42, @"Studio"), @"Synced 42% of files from Studio."
    );
}


@end
