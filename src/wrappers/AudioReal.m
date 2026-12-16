#import "AudioReal.h"

#import <AVFoundation/AVFoundation.h>

static int32_t const timescale = 600;

static int64_t const systemPauseConfirmationDelay = NSEC_PER_SEC / 4;
static void *timeControlStatusContext = &timeControlStatusContext;

static NSTimeInterval seconds(CMTime time)
{
    Float64 value = CMTimeGetSeconds(time);
    return isfinite(value) ? MAX(0, value) : 0;
}

@implementation AudioReal {
    AVQueuePlayer *_player;
    // The queue player still reports a finished item as current when it posts
    // the end notification, so items() cannot tell current from next.
    AVPlayerItem *_currentItem;
    AVPlayerItem *_nextItem;
    NSArray<id<NSObject>> *_finishedObservers;
    id _positionObserver;
    // Together these tell a pause or resume made by the system from the
    // status changes that follow the wrapper's own commands.
    BOOL _isPlaybackRequested;
    BOOL _isSystemPaused;
}

@synthesize onTrackFinished = _onTrackFinished;
@synthesize onPlaybackPositionChanged = _onPlaybackPositionChanged;
@synthesize onSystemPaused = _onSystemPaused;
@synthesize onSystemResumed = _onSystemResumed;

- (instancetype)init
{
    self = [super init];
    if (self) {
        _player = [[AVQueuePlayer alloc] init];
        _player.actionAtItemEnd = AVPlayerActionAtItemEndAdvance;
#if TARGET_OS_IOS
        [[AVAudioSession sharedInstance]
            setCategory:AVAudioSessionCategoryPlayback
                  error:NULL];
#endif
        [self observeFinishedItems];
        [self observePosition];
        [self observeTimeControlStatus];
    }
    return self;
}

// The app's one instance lives as long as the app, so this never runs, let
// alone off the main thread.
- (void)dealloc
{
    for (id<NSObject> observer in _finishedObservers) {
        [[NSNotificationCenter defaultCenter] removeObserver:observer];
    }
    [_player removeTimeObserver:_positionObserver];
    [_player removeObserver:self
                 forKeyPath:@"timeControlStatus"
                    context:timeControlStatusContext];
}

- (NSTimeInterval)playbackPosition
{
    return seconds(_player.currentTime);
}

- (NSTimeInterval)currentTrackDuration
{
    return _currentItem ? seconds(_currentItem.duration) : 0;
}

- (void)play:(NSURL *)trackURL
        from:(NSTimeInterval)timeIndex
    thenPlay:(nullable NSURL *)nextTrackURL
{
    [self removeAllItems];
    _isSystemPaused = NO;
    _currentItem = [self insert:trackURL];
    [self replaceNextTrackWith:nextTrackURL];
    // AVPlayer clamps a seek past the end to the item's duration.
    [_player seekToTime:CMTimeMakeWithSeconds(timeIndex, timescale)];
#if TARGET_OS_IOS
    [[AVAudioSession sharedInstance] setActive:YES error:NULL];
#endif
    [self requestPlayback];
}

// The queue player reports itself paused while the items are set up, which
// must not pass for a system pause, so the request is only recorded here.
- (void)requestPlayback
{
    _isPlaybackRequested = YES;
    [_player play];
}

- (void)replaceNextTrackWith:(nullable NSURL *)nextTrackURL
{
    if (_nextItem) {
        [_player removeItem:_nextItem];
    }
    _nextItem = nextTrackURL ? [self insert:nextTrackURL] : nil;
}

// Playback the system paused is left untouched: with the items removed the
// system has nothing to resume, and pausing again withdraws the resume.
- (void)stop
{
    _isPlaybackRequested = NO;
    if (_isSystemPaused) {
        return;
    }
    [self pauseAndRemoveAllItems];
}

- (void)pauseAndRemoveAllItems
{
    [_player pause];
    [self removeAllItems];
}

- (AVPlayerItem *)insert:(NSURL *)trackURL
{
    AVPlayerItem *item = [AVPlayerItem playerItemWithURL:trackURL];
    [_player insertItem:item afterItem:nil];
    return item;
}

- (void)removeAllItems
{
    [_player removeAllItems];
    _currentItem = nil;
    _nextItem = nil;
}

// A failed item is reported as finished so the player advances past it
// instead of waiting forever.
- (void)observeFinishedItems
{
    NSArray<NSNotificationName> *names = @[
        AVPlayerItemDidPlayToEndTimeNotification,
        AVPlayerItemFailedToPlayToEndTimeNotification,
    ];
    __weak typeof(self) weakSelf = self;
    NSMutableArray<id<NSObject>> *observers = [NSMutableArray array];
    for (NSNotificationName name in names) {
        id<NSObject> observer = [[NSNotificationCenter defaultCenter]
            addObserverForName:name
                        object:nil
                         queue:[NSOperationQueue mainQueue]
                    usingBlock:^(NSNotification *notification) {
                        [weakSelf itemDidFinish:notification.object];
                    }];
        [observers addObject:observer];
    }
    _finishedObservers = [observers copy];
}

- (void)itemDidFinish:(nullable AVPlayerItem *)item
{
    if (!item || item != _currentItem) {
        return;
    }
    _currentItem = _nextItem;
    _nextItem = nil;
    if (!_currentItem) {
        _isPlaybackRequested = NO;
    }
    if (_onTrackFinished) {
        _onTrackFinished();
    }
}

- (void)observePosition
{
    __weak typeof(self) weakSelf = self;
    _positionObserver = [_player
        addPeriodicTimeObserverForInterval:CMTimeMakeWithSeconds(0.5, timescale)
                                     queue:dispatch_get_main_queue()
                                usingBlock:^(CMTime time) {
                                    [weakSelf positionDidChange:seconds(time)];
                                }];
}

- (void)positionDidChange:(NSTimeInterval)position
{
    if (_onPlaybackPositionChanged) {
        _onPlaybackPositionChanged(position);
    }
}

- (void)observeTimeControlStatus
{
    [_player addObserver:self
              forKeyPath:@"timeControlStatus"
                 options:0
                 context:timeControlStatusContext];
}

- (void
)observeValueForKeyPath:(nullable NSString *)keyPath
               ofObject:(nullable id)object
                 change:(nullable NSDictionary<NSKeyValueChangeKey, id> *)change
                context:(nullable void *)context
{
    if (context != timeControlStatusContext) {
        [super observeValueForKeyPath:keyPath
                             ofObject:object
                               change:change
                              context:context];
        return;
    }
    if (NSThread.isMainThread) {
        [self timeControlStatusDidChange];
        return;
    }
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        [weakSelf timeControlStatusDidChange];
    });
}

- (void)timeControlStatusDidChange
{
    switch (_player.timeControlStatus) {
    case AVPlayerTimeControlStatusPaused:
        if ([self isPausedBySystem]) {
            [self confirmSystemPauseAfterDelay];
        }
        break;
    case AVPlayerTimeControlStatusPlaying:
        if (_isSystemPaused) {
            [self systemDidResume];
        }
        break;
    case AVPlayerTimeControlStatusWaitingToPlayAtSpecifiedRate: break;
    }
}

- (BOOL)isPausedBySystem
{
    return _isPlaybackRequested && !_isSystemPaused && _player.currentItem
        && _player.timeControlStatus == AVPlayerTimeControlStatusPaused
        && _player.rate == 0;
}

// When -stop is followed at once by -play:from:thenPlay:, the queue player
// applies the pause late: for some tens of milliseconds after playback is
// requested it reports itself paused at rate zero, then recovers by itself.
// A pause made by the system lasts.
- (void)confirmSystemPauseAfterDelay
{
    __weak typeof(self) weakSelf = self;
    dispatch_after(
        dispatch_time(DISPATCH_TIME_NOW, systemPauseConfirmationDelay),
        dispatch_get_main_queue(),
        ^{ [weakSelf confirmSystemPause]; }
    );
}

- (void)confirmSystemPause
{
    if ([self isPausedBySystem]) {
        [self systemDidPause];
    }
}

- (void)systemDidPause
{
    _isSystemPaused = YES;
    if (_onSystemPaused) {
        _onSystemPaused();
    }
}

// The items the system resumed may no longer be what the queue holds, so
// playback restarts from whatever is current now.
- (void)systemDidResume
{
    _isSystemPaused = NO;
    _isPlaybackRequested = NO;
    [self pauseAndRemoveAllItems];
    if (_onSystemResumed) {
        _onSystemResumed();
    }
}

@end
