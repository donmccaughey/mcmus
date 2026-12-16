#import <XCTest/XCTest.h>

#import "AudioFake.h"
#import "NotificationCounter.h"
#import "NowPlayingFake.h"
#import "Player.h"
#import "Track.h"

@interface PlayerTests : XCTestCase
@end

@implementation PlayerTests {
    Track *_first;
    Track *_second;
    Track *_third;
    AudioFake *_audio;
    NowPlayingFake *_nowPlaying;
}

- (void)setUp
{
    [super setUp];
    _first = [[Track alloc] initWithTrackName:@"First"
                                    albumName:@"Album"
                                   artistName:@"Artist"
                                         path:@"/Music/Artist/Album/First.mp3"];
    _second =
        [[Track alloc] initWithTrackName:@"Second"
                               albumName:@"Album"
                              artistName:@"Artist"
                                    path:@"/Music/Artist/Album/Second.mp3"];
    _third = [[Track alloc] initWithTrackName:@"Third"
                                    albumName:@"Album"
                                   artistName:@"Artist"
                                         path:@"/Music/Artist/Album/Third.m4a"];
    _audio = [[AudioFake alloc] init];
    _nowPlaying = [[NowPlayingFake alloc] init];
}

- (Player *)makePlayer:(NSArray<Track *> *)tracks
{
    Player *player = [[Player alloc] initWithAudio:_audio
                                        nowPlaying:_nowPlaying];
    for (Track *track in tracks) {
        [player.queue add:track];
    }
    return player;
}

- (Player *)makePlayingPlayer:(NSArray<Track *> *)tracks
{
    Player *player = [self makePlayer:tracks];
    [player play];
    [_audio clearCalls];
    return player;
}

- (void)testNewPlayerIsStoppedWithEmptyQueue
{
    Player *player = [self makePlayer:@[]];
    XCTAssertTrue(player.queue.isEmpty);
    XCTAssertNil(player.currentTrack);
    XCTAssertNil(player.nextTrack);
    XCTAssertEqual(player.timeIndex, 0.0);
    XCTAssertFalse(player.isPlaying);
}

- (void)testCurrentAndNextTrackComeFromTheHeadOfTheQueue
{
    XCTAssertEqualObjects([self makePlayer:@[_first]].currentTrack, _first);
    XCTAssertNil([self makePlayer:@[_first]].nextTrack);
    XCTAssertEqualObjects(
        ([self makePlayer:@[_first, _second]].nextTrack), _second
    );
    XCTAssertEqualObjects(
        ([self makePlayer:@[_first, _second, _third]].nextTrack), _second
    );
}

- (void)testCommandsAreIgnoredWhileQueueIsEmpty
{
    Player *player = [self makePlayer:@[]];
    [player play];
    [player stop];
    [player back];
    [player next];
    [player clear];
    XCTAssertEqual(_audio.calls.count, 0UL);
    XCTAssertEqual(player.timeIndex, 0.0);
    XCTAssertFalse(player.isPlaying);
}

- (void)testPlayStartsCurrentTrackAtTimeIndexWithNextTrack
{
    Player *player = [self makePlayer:@[_first, _second, _third]];
    [player play];
    XCTAssertEqualObjects(_audio.calls, @[[AudioFakeCall play:_first.url
                                                         from:0
                                                     thenPlay:_second.url]]);
    XCTAssertTrue(player.isPlaying);
}

- (void)testPlayIsIgnoredWhileInPlayback
{
    Player *player = [self makePlayingPlayer:@[_first]];
    [player play];
    XCTAssertEqual(_audio.calls.count, 0UL);
    XCTAssertTrue(player.isPlaying);
}

- (void)testStopRecordsPositionAndStopsAudio
{
    Player *player = [self makePlayingPlayer:@[_first]];
    _audio.playbackPosition = 12.5;
    [player stop];
    XCTAssertEqualObjects(_audio.calls, @[AudioFakeCall.stop]);
    XCTAssertEqual(player.timeIndex, 12.5);
    XCTAssertFalse(player.isPlaying);
}

- (void)testStopIsIgnoredWhileStopped
{
    Player *player = [self makePlayer:@[_first]];
    [player stop];
    XCTAssertEqual(_audio.calls.count, 0UL);
}

- (void)testPlayAfterStopResumesAtRecordedTimeIndex
{
    Player *player = [self makePlayingPlayer:@[_first, _second]];
    _audio.playbackPosition = 30;
    [player stop];
    [_audio clearCalls];
    [player play];
    XCTAssertEqualObjects(_audio.calls, @[[AudioFakeCall play:_first.url
                                                         from:30
                                                     thenPlay:_second.url]]);
}

- (void)testBackWhileStoppedResetsTimeIndex
{
    Player *player = [self makePlayingPlayer:@[_first]];
    _audio.playbackPosition = 5;
    [player stop];
    [_audio clearCalls];
    [player back];
    XCTAssertEqual(player.timeIndex, 0.0);
    XCTAssertEqual(_audio.calls.count, 0UL);
    XCTAssertEqualObjects(player.currentTrack, _first);
}

- (void)testBackWhileInPlaybackRestartsCurrentTrack
{
    Player *player = [self makePlayingPlayer:@[_first, _second]];
    [_audio reportPosition:5];
    [player back];
    XCTAssertEqual(player.timeIndex, 0.0);
    XCTAssertEqualObjects(_audio.calls, @[[AudioFakeCall play:_first.url
                                                         from:0
                                                     thenPlay:_second.url]]);
    XCTAssertTrue(player.isPlaying);
}

- (void)testNextWhileStoppedDiscardsCurrentTrack
{
    Player *player = [self makePlayingPlayer:@[_first, _second]];
    _audio.playbackPosition = 5;
    [player stop];
    [_audio clearCalls];
    [player next];
    XCTAssertEqual(player.timeIndex, 0.0);
    XCTAssertEqualObjects(player.queue.tracks, @[_second]);
    XCTAssertEqual(_audio.calls.count, 0UL);
    XCTAssertFalse(player.isPlaying);
}

- (void)testNextWhileInPlaybackWithNextTrackPlaysIt
{
    Player *player = [self makePlayingPlayer:@[_first, _second, _third]];
    [player next];
    XCTAssertEqualObjects(player.queue.tracks, (@[_second, _third]));
    XCTAssertEqual(player.timeIndex, 0.0);
    XCTAssertEqualObjects(_audio.calls, @[[AudioFakeCall play:_second.url
                                                         from:0
                                                     thenPlay:_third.url]]);
    XCTAssertTrue(player.isPlaying);
}

- (void)testNextWhileInPlaybackWithoutNextTrackStops
{
    Player *player = [self makePlayingPlayer:@[_first]];
    [player next];
    XCTAssertTrue(player.queue.isEmpty);
    XCTAssertEqual(player.timeIndex, 0.0);
    XCTAssertEqualObjects(_audio.calls, @[AudioFakeCall.stop]);
    XCTAssertFalse(player.isPlaying);
}

- (void)testClearWhileStoppedEmptiesQueue
{
    Player *player = [self makePlayingPlayer:@[_first, _second]];
    _audio.playbackPosition = 5;
    [player stop];
    [_audio clearCalls];
    [player clear];
    XCTAssertTrue(player.queue.isEmpty);
    XCTAssertEqual(player.timeIndex, 0.0);
    XCTAssertEqual(_audio.calls.count, 0UL);
}

- (void)testClearWhileInPlaybackStops
{
    Player *player = [self makePlayingPlayer:@[_first, _second]];
    [player clear];
    XCTAssertTrue(player.queue.isEmpty);
    XCTAssertEqual(player.timeIndex, 0.0);
    XCTAssertEqualObjects(_audio.calls, @[AudioFakeCall.stop]);
    XCTAssertFalse(player.isPlaying);
}

- (void)testFinishedTrackIsRemovedAndNextTrackIsQueuedForAudio
{
    Player *player = [self makePlayingPlayer:@[_first, _second, _third]];
    [_audio reportPosition:180];
    [_audio finishCurrentTrack];
    XCTAssertEqualObjects(player.queue.tracks, (@[_second, _third]));
    XCTAssertEqualObjects(player.currentTrack, _second);
    XCTAssertEqual(player.timeIndex, 0.0);
    XCTAssertEqualObjects(_audio.calls, @[[AudioFakeCall
                                            replaceNextTrack:_third.url]]);
    XCTAssertTrue(player.isPlaying);
}

- (void)testFinishedLastTrackEmptiesQueueAndStops
{
    Player *player = [self makePlayingPlayer:@[_first]];
    [_audio finishCurrentTrack];
    XCTAssertTrue(player.queue.isEmpty);
    XCTAssertEqual(player.timeIndex, 0.0);
    XCTAssertFalse(player.isPlaying);
    XCTAssertEqual(_audio.calls.count, 0UL);
}

- (void)testPositionReportsUpdateTimeIndexWhileInPlayback
{
    Player *player = [self makePlayingPlayer:@[_first]];
    [_audio reportPosition:42.25];
    XCTAssertEqual(player.timeIndex, 42.25);
}

- (void)testPositionReportsAreIgnoredWhileStopped
{
    Player *player = [self makePlayer:@[_first]];
    [_audio reportPosition:42.25];
    XCTAssertEqual(player.timeIndex, 0.0);
}

- (void)testTrackAddedDuringPlaybackBecomesAudioNextTrack
{
    Player *player = [self makePlayingPlayer:@[_first]];
    [player.queue add:_second];
    XCTAssertEqualObjects(_audio.calls, @[[AudioFakeCall
                                            replaceNextTrack:_second.url]]);
}

- (void)testTrackAddedBehindAudioNextTrackDoesNotTouchAudio
{
    Player *player = [self makePlayingPlayer:@[_first, _second]];
    [player.queue add:_third];
    XCTAssertEqual(_audio.calls.count, 0UL);
}

- (void)testTrackAddedAfterFinishedTrackBecomesAudioNextTrack
{
    Player *player = [self makePlayingPlayer:@[_first, _second]];
    [_audio finishCurrentTrack];
    XCTAssertEqual(_audio.calls.count, 0UL);
    [player.queue add:_second];
    XCTAssertEqualObjects(_audio.calls, @[[AudioFakeCall
                                            replaceNextTrack:_second.url]]);
}

- (void)testTrackAddedBehindAudioNextTrackAfterNextDoesNotTouchAudio
{
    Player *player = [self makePlayingPlayer:@[_first, _second, _third]];
    [player next];
    [_audio clearCalls];
    [player.queue add:_first];
    XCTAssertEqual(_audio.calls.count, 0UL);
}

- (void)testTrackAddedWhileStoppedDoesNotTouchAudio
{
    Player *player = [self makePlayer:@[_first]];
    [player.queue add:_second];
    XCTAssertEqual(_audio.calls.count, 0UL);
}

- (void)testPlayingAndStoppingEachPostDidChange
{
    Player *player = [self makePlayer:@[_first]];
    NotificationCounter *changes =
        [[NotificationCounter alloc] initWithName:Player.didChangeNotification
                                           object:player];
    [player play];
    XCTAssertEqual(changes.count, 1UL);
    [player stop];
    XCTAssertEqual(changes.count, 2UL);
}

- (void)testPositionReportsDoNotPostDidChange
{
    Player *player = [self makePlayingPlayer:@[_first]];
    NotificationCounter *changes =
        [[NotificationCounter alloc] initWithName:Player.didChangeNotification
                                           object:player];
    [_audio reportPosition:42.25];
    XCTAssertEqual(player.timeIndex, 42.25);
    XCTAssertEqual(changes.count, 0UL);
}

- (void)testSystemPauseInPlaybackRecordsPositionAndStops
{
    Player *player = [self makePlayingPlayer:@[_first]];
    NotificationCounter *changes =
        [[NotificationCounter alloc] initWithName:Player.didChangeNotification
                                           object:player];
    _audio.playbackPosition = 12.5;
    [_audio systemPause];
    XCTAssertEqualObjects(_audio.calls, @[AudioFakeCall.stop]);
    XCTAssertEqual(player.timeIndex, 12.5);
    XCTAssertFalse(player.isPlaying);
    XCTAssertEqual(changes.count, 1UL);
}

- (void)testSystemPauseIsIgnoredWhileStopped
{
    Player *player = [self makePlayer:@[_first]];
    NotificationCounter *changes =
        [[NotificationCounter alloc] initWithName:Player.didChangeNotification
                                           object:player];
    [_audio systemPause];
    XCTAssertEqual(_audio.calls.count, 0UL);
    XCTAssertEqual(changes.count, 0UL);
}

- (void)testSystemResumeWhileStoppedPlaysCurrentTrackAtTimeIndex
{
    Player *player = [self makePlayingPlayer:@[_first, _second]];
    _audio.playbackPosition = 30;
    [_audio systemPause];
    [_audio clearCalls];
    NotificationCounter *changes =
        [[NotificationCounter alloc] initWithName:Player.didChangeNotification
                                           object:player];
    [_audio systemResume];
    XCTAssertEqualObjects(_audio.calls, @[[AudioFakeCall play:_first.url
                                                         from:30
                                                     thenPlay:_second.url]]);
    XCTAssertTrue(player.isPlaying);
    XCTAssertEqual(changes.count, 1UL);
}

- (void)testSystemResumeAfterNextPlaysNewCurrentTrackFromStart
{
    Player *player = [self makePlayingPlayer:@[_first, _second, _third]];
    _audio.playbackPosition = 30;
    [_audio systemPause];
    [player next];
    [_audio clearCalls];
    [_audio systemResume];
    XCTAssertEqualObjects(_audio.calls, @[[AudioFakeCall play:_second.url
                                                         from:0
                                                     thenPlay:_third.url]]);
    XCTAssertTrue(player.isPlaying);
}

- (void)testSystemResumeIsIgnoredWhileQueueIsEmpty
{
    Player *player = [self makePlayingPlayer:@[_first]];
    [_audio systemPause];
    [player clear];
    [_audio clearCalls];
    [_audio systemResume];
    XCTAssertEqual(_audio.calls.count, 0UL);
    XCTAssertFalse(player.isPlaying);
}

- (void)testSystemResumeIsIgnoredWhileInPlayback
{
    Player *player = [self makePlayingPlayer:@[_first]];
    [_audio systemResume];
    XCTAssertEqual(_audio.calls.count, 0UL);
    XCTAssertTrue(player.isPlaying);
}

- (void)testFinishedLastTrackPostsDidChange
{
    Player *player = [self makePlayingPlayer:@[_first]];
    NotificationCounter *changes =
        [[NotificationCounter alloc] initWithName:Player.didChangeNotification
                                           object:player];
    [_audio finishCurrentTrack];
    XCTAssertFalse(player.isPlaying);
    XCTAssertEqual(changes.count, 1UL);
}

- (void)testNowPlayingIsNotShownForANewPlayer
{
    [self makePlayer:@[]];
    XCTAssertFalse(_nowPlaying.isShowing);
    XCTAssertEqual(_nowPlaying.showCount, 0UL);
}

- (void)testNowPlayingShowsTheFirstQueuedTrackAsStopped
{
    [self makePlayer:@[_first, _second]];
    XCTAssertEqualObjects(_nowPlaying.trackName, @"First");
    XCTAssertEqualObjects(_nowPlaying.albumName, @"Album");
    XCTAssertEqualObjects(_nowPlaying.artistName, @"Artist");
    XCTAssertEqual(_nowPlaying.duration, 0.0);
    XCTAssertEqual(_nowPlaying.timeIndex, 0.0);
    XCTAssertFalse(_nowPlaying.isPlaying);
    XCTAssertEqual(_nowPlaying.showCount, 1UL);
}

- (void)testNowPlayingShowsPlaybackOnPlay
{
    Player *player = [self makePlayer:@[_first]];
    [player play];
    XCTAssertEqualObjects(_nowPlaying.trackName, @"First");
    XCTAssertTrue(_nowPlaying.isPlaying);
}

- (void)testNowPlayingShowsTheStoppedTimeIndexOnStop
{
    Player *player = [self makePlayingPlayer:@[_first]];
    _audio.playbackPosition = 12.5;
    [player stop];
    XCTAssertEqualObjects(_nowPlaying.trackName, @"First");
    XCTAssertEqual(_nowPlaying.timeIndex, 12.5);
    XCTAssertFalse(_nowPlaying.isPlaying);
}

- (void)testNowPlayingResumesFromTheStoppedTimeIndexOnPlay
{
    Player *player = [self makePlayingPlayer:@[_first]];
    _audio.playbackPosition = 12.5;
    [player stop];
    [player play];
    XCTAssertEqual(_nowPlaying.timeIndex, 12.5);
    XCTAssertTrue(_nowPlaying.isPlaying);
}

- (void)testNowPlayingShowsTimeIndexZeroOnBack
{
    Player *player = [self makePlayingPlayer:@[_first]];
    [_audio reportPosition:30];
    [player back];
    XCTAssertEqual(_nowPlaying.timeIndex, 0.0);
    XCTAssertTrue(_nowPlaying.isPlaying);
}

- (void)testNowPlayingShowsTheNextTrackOnNext
{
    Player *player = [self makePlayingPlayer:@[_first, _second]];
    [player next];
    XCTAssertEqualObjects(_nowPlaying.trackName, @"Second");
    XCTAssertEqual(_nowPlaying.timeIndex, 0.0);
    XCTAssertTrue(_nowPlaying.isPlaying);
}

- (void)testNowPlayingShowsTheNextTrackOnNextWhileStopped
{
    Player *player = [self makePlayer:@[_first, _second]];
    [player next];
    XCTAssertEqualObjects(_nowPlaying.trackName, @"Second");
    XCTAssertFalse(_nowPlaying.isPlaying);
}

- (void)testNowPlayingShowsTheNextTrackWhenTheCurrentTrackFinishes
{
    [self makePlayingPlayer:@[_first, _second]];
    [_audio reportPosition:30];
    [_audio finishCurrentTrack];
    XCTAssertEqualObjects(_nowPlaying.trackName, @"Second");
    XCTAssertEqual(_nowPlaying.timeIndex, 0.0);
    XCTAssertTrue(_nowPlaying.isPlaying);
}

- (void)testNowPlayingIsClearedWhenTheLastTrackFinishes
{
    [self makePlayingPlayer:@[_first]];
    [_audio finishCurrentTrack];
    XCTAssertFalse(_nowPlaying.isShowing);
    XCTAssertEqual(_nowPlaying.clearCount, 1UL);
}

- (void)testNowPlayingIsClearedOnNextPastTheLastTrack
{
    Player *player = [self makePlayingPlayer:@[_first]];
    [player next];
    XCTAssertFalse(_nowPlaying.isShowing);
}

- (void)testNowPlayingIsClearedOnClear
{
    Player *player = [self makePlayingPlayer:@[_first, _second]];
    [player clear];
    XCTAssertFalse(_nowPlaying.isShowing);
    XCTAssertEqual(_nowPlaying.clearCount, 1UL);
}

- (void)testNowPlayingIsNotUpdatedWhenTracksAreQueuedBehindTheCurrentTrack
{
    Player *player = [self makePlayingPlayer:@[_first]];
    NSUInteger showCount = _nowPlaying.showCount;
    [player.queue add:_second];
    XCTAssertEqual(_nowPlaying.showCount, showCount);
}

- (void)testNowPlayingShowsTheDurationOnceTheAudioWrapperReportsIt
{
    [self makePlayingPlayer:@[_first]];
    [_audio reportPosition:0.5];
    XCTAssertEqual(_nowPlaying.duration, 0.0);
    _audio.currentTrackDuration = 180;
    [_audio reportPosition:1];
    XCTAssertEqual(_nowPlaying.duration, 180.0);
    XCTAssertEqual(_nowPlaying.timeIndex, 1.0);
}

- (void)testNowPlayingIsNotUpdatedByOrdinaryPositionChanges
{
    [self makePlayingPlayer:@[_first]];
    _audio.currentTrackDuration = 180;
    [_audio reportPosition:1];
    NSUInteger showCount = _nowPlaying.showCount;
    [_audio reportPosition:1.5];
    [_audio reportPosition:2];
    XCTAssertEqual(_nowPlaying.showCount, showCount);
}

- (void)testNowPlayingKeepsTheDurationAfterStopAndBack
{
    Player *player = [self makePlayingPlayer:@[_first]];
    _audio.currentTrackDuration = 180;
    [_audio reportPosition:1];
    [player stop];
    _audio.currentTrackDuration = 0;
    XCTAssertEqual(_nowPlaying.duration, 180.0);
    [player back];
    XCTAssertEqual(_nowPlaying.duration, 180.0);
    [player play];
    XCTAssertEqual(_nowPlaying.duration, 180.0);
}

- (void)testNowPlayingShowsADurationLoadedSinceTheLastPositionChangeOnStop
{
    Player *player = [self makePlayingPlayer:@[_first]];
    _audio.currentTrackDuration = 180;
    [player stop];
    XCTAssertEqual(_nowPlaying.duration, 180.0);
}

- (void)testNowPlayingForgetsTheDurationWhenTheCurrentTrackChanges
{
    Player *player = [self makePlayingPlayer:@[_first, _second]];
    _audio.currentTrackDuration = 180;
    [_audio reportPosition:1];
    _audio.currentTrackDuration = 0;
    [player next];
    XCTAssertEqualObjects(_nowPlaying.trackName, @"Second");
    XCTAssertEqual(_nowPlaying.duration, 0.0);
}

- (void)testNowPlayingShowsThePreloadedDurationWhenTheCurrentTrackFinishes
{
    [self makePlayingPlayer:@[_first, _second]];
    _audio.currentTrackDuration = 180;
    [_audio reportPosition:1];
    _audio.currentTrackDuration = 240;
    [_audio finishCurrentTrack];
    XCTAssertEqualObjects(_nowPlaying.trackName, @"Second");
    XCTAssertEqual(_nowPlaying.duration, 240.0);
}

- (void)testNowPlayingCommandsRunThePlayerCommands
{
    Player *player = [self makePlayer:@[_first, _second]];
    [_nowPlaying sendPlay];
    XCTAssertTrue(player.isPlaying);
    [_audio reportPosition:30];
    [_nowPlaying sendBack];
    XCTAssertEqual(player.timeIndex, 0.0);
    [_nowPlaying sendNext];
    XCTAssertEqualObjects(player.currentTrack, _second);
    [_nowPlaying sendStop];
    XCTAssertFalse(player.isPlaying);
}

- (void)testNowPlayingFollowsSystemPauseAndResume
{
    [self makePlayingPlayer:@[_first]];
    _audio.playbackPosition = 12.5;
    [_audio systemPause];
    XCTAssertFalse(_nowPlaying.isPlaying);
    XCTAssertEqual(_nowPlaying.timeIndex, 12.5);
    [_audio systemResume];
    XCTAssertTrue(_nowPlaying.isPlaying);
    XCTAssertEqual(_nowPlaying.timeIndex, 12.5);
}

@end
