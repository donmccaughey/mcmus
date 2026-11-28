#import <XCTest/XCTest.h>

#import "TrackMetadata.h"

@interface TrackMetadataTests : XCTestCase
@end

static TrackMetadata *metadata(
    NSString *relativePath, unsigned long long size, NSUInteger fileHash
)
{
    return [[TrackMetadata alloc] initWithRelativePath:relativePath
                                                  size:size
                                              fileHash:fileHash];
}

@implementation TrackMetadataTests

#pragma mark - isEqual: tests

- (void)testIsEqualToItself;
{
    TrackMetadata *tune = metadata(@"Tune.m4a", 5, 7);

    XCTAssertEqualObjects(tune, tune);
}

- (void)testIsEqualWhenPathSizeAndFileHashMatch;
{
    // A mutable copy keeps the two paths from being the same string object.
    NSString *samePath = [@"Tune.m4a" mutableCopy];

    XCTAssertEqualObjects(
        metadata(@"Tune.m4a", 5, 7), metadata(samePath, 5, 7)
    );
}

- (void)testIsNotEqualWhenPathDiffers;
{
    XCTAssertNotEqualObjects(
        metadata(@"Tune.m4a", 5, 7), metadata(@"Other.m4a", 5, 7)
    );
}

- (void)testIsNotEqualWhenSizeDiffers;
{
    XCTAssertNotEqualObjects(
        metadata(@"Tune.m4a", 5, 7), metadata(@"Tune.m4a", 6, 7)
    );
}

- (void)testIsNotEqualWhenFileHashDiffers;
{
    XCTAssertNotEqualObjects(
        metadata(@"Tune.m4a", 5, 7), metadata(@"Tune.m4a", 5, 8)
    );
}

- (void)testIsNotEqualToObjectOfAnotherClass;
{
    XCTAssertNotEqualObjects(metadata(@"Tune.m4a", 5, 7), @"Tune.m4a");
}

- (void)testIsNotEqualToNil;
{
    XCTAssertFalse([metadata(@"Tune.m4a", 5, 7) isEqual:nil]);
}

#pragma mark - isEqualToTrackMetadata: tests

- (void)testIsEqualToTrackMetadataWhenPathSizeAndFileHashMatch;
{
    TrackMetadata *tune = metadata(@"Tune.m4a", 5, 7);

    XCTAssertTrue([tune isEqualToTrackMetadata:metadata(@"Tune.m4a", 5, 7)]);
}

- (void)testIsNotEqualToTrackMetadataWhenSizeDiffers;
{
    TrackMetadata *tune = metadata(@"Tune.m4a", 5, 7);

    XCTAssertFalse([tune isEqualToTrackMetadata:metadata(@"Tune.m4a", 6, 7)]);
}

#pragma mark - hash tests

- (void)testHashMatchesForEqualMetadata;
{
    XCTAssertEqual(
        metadata(@"Tune.m4a", 5, 7).hash, metadata(@"Tune.m4a", 5, 7).hash
    );
}

- (void)testHashDiffersWhenPathDiffers;
{
    XCTAssertNotEqual(
        metadata(@"Tune.m4a", 5, 7).hash, metadata(@"Other.m4a", 5, 7).hash
    );
}

- (void)testHashDiffersWhenSizeDiffers;
{
    XCTAssertNotEqual(
        metadata(@"Tune.m4a", 5, 7).hash, metadata(@"Tune.m4a", 6, 7).hash
    );
}

- (void)testHashDiffersWhenFileHashDiffers;
{
    XCTAssertNotEqual(
        metadata(@"Tune.m4a", 5, 7).hash, metadata(@"Tune.m4a", 5, 8).hash
    );
}

- (void)testEqualMetadataIsFoundInSet;
{
    NSSet<TrackMetadata *> *tracks =
        [NSSet setWithObject:metadata(@"Tune.m4a", 5, 7)];

    XCTAssertTrue([tracks containsObject:metadata(@"Tune.m4a", 5, 7)]);
}

@end
