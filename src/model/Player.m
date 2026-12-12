#import "Player.h"

@implementation Player {
    BOOL _isMutatingQueue;
    // Replacing the audio wrapper's next track discards what it has preloaded,
    // so the player remembers what it sent and only replaces on a change.
    NSURL *_Nullable _audioNextTrackURL;
}

+ (NSNotificationName)didChangeNotification
{
    return @"PlayerDidChange";
}

- (instancetype)initWithAudio:(id<Audio>)audio;
{
    self = [super init];
    if (!self) return nil;

    _audio = audio;
    _queue = [[Queue alloc] init];
    [[NSNotificationCenter defaultCenter]
        addObserver:self
           selector:@selector(queueDidChange)
               name:Queue.didChangeNotification
             object:_queue];
    __weak typeof(self) weakSelf = self;
    audio.onTrackFinished = ^{ [weakSelf audioDidFinishCurrentTrack]; };
    audio.onPlaybackPositionChanged = ^(NSTimeInterval position) {
        [weakSelf audioPositionDidChangeTo:position];
    };
    audio.onSystemPaused = ^{ [weakSelf stop]; };
    audio.onSystemResumed = ^{ [weakSelf play]; };

    return self;
}

- (instancetype)init;
{
    [self doesNotRecognizeSelector:_cmd];
    return nil;
}

- (nullable Track *)currentTrack
{
    return _queue.queuedTracks.firstObject.track;
}

- (nullable Track *)nextTrack
{
    NSArray<QueuedTrack *> *queuedTracks = _queue.queuedTracks;
    return queuedTracks.count > 1 ? queuedTracks[1].track : nil;
}

- (void)play
{
    if (!self.currentTrack || _isPlaying) {
        return;
    }
    [self playCurrentTrackFrom:_timeIndex];
    [self updateIsPlaying:YES];
}

- (void)stop
{
    if (_queue.isEmpty || !_isPlaying) {
        return;
    }
    _timeIndex = _audio.playbackPosition;
    [self stopAudio];
}

- (void)back
{
    if (!self.currentTrack) {
        return;
    }
    _timeIndex = 0;
    if (_isPlaying) {
        [self playCurrentTrackFrom:0];
    }
}

- (void)next
{
    if (_queue.isEmpty) {
        return;
    }
    _timeIndex = 0;
    [self mutateQueue:^{ [self->_queue removeFirst]; }];
    if (!_isPlaying) {
        return;
    }
    if (self.currentTrack) {
        [self playCurrentTrackFrom:0];
    } else {
        [self stopAudio];
    }
}

- (void)clear
{
    if (_queue.isEmpty) {
        return;
    }
    _timeIndex = 0;
    [self mutateQueue:^{ [self->_queue clear]; }];
    if (_isPlaying) {
        [self stopAudio];
    }
}

- (void)playCurrentTrackFrom:(NSTimeInterval)timeIndex
{
    NSURL *nextTrackURL = self.nextTrack.url;
    [_audio play:self.currentTrack.url from:timeIndex thenPlay:nextTrackURL];
    _audioNextTrackURL = nextTrackURL;
}

- (void)syncAudioNextTrack
{
    NSURL *nextTrackURL = self.nextTrack.url;
    if (nextTrackURL == _audioNextTrackURL ||
        [nextTrackURL isEqual:_audioNextTrackURL])
    {
        return;
    }
    [_audio replaceNextTrackWith:nextTrackURL];
    _audioNextTrackURL = nextTrackURL;
}

- (void)stopAudio
{
    [_audio stop];
    [self updateIsPlaying:NO];
}

// Every caller has checked that the value changes, so this posts once per
// command, after the command's other state is settled.
- (void)updateIsPlaying:(BOOL)isPlaying
{
    _isPlaying = isPlaying;
    [[NSNotificationCenter defaultCenter]
        postNotificationName:Player.didChangeNotification
                      object:self];
}

// The player's own commands tell the audio wrapper what to play next
// themselves, so only changes made by others need syncing here.
- (void)mutateQueue:(void(NS_NOESCAPE ^)(void))mutate
{
    _isMutatingQueue = YES;
    mutate();
    _isMutatingQueue = NO;
}

- (void)queueDidChange
{
    if (!_isPlaying || _isMutatingQueue) {
        return;
    }
    [self syncAudioNextTrack];
}

// The audio wrapper has already moved on to the next track, leaving nothing
// queued after it, so only the queue needs to catch up.
- (void)audioDidFinishCurrentTrack
{
    if (!_isPlaying) {
        return;
    }
    _timeIndex = 0;
    _audioNextTrackURL = nil;
    [self mutateQueue:^{ [self->_queue removeFirst]; }];
    if (_queue.isEmpty) {
        [self updateIsPlaying:NO];
    } else {
        [self syncAudioNextTrack];
    }
}

- (void)audioPositionDidChangeTo:(NSTimeInterval)position
{
    if (_isPlaying) {
        _timeIndex = position;
    }
}

@end
