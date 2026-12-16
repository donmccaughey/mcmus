#import "Player.h"

@implementation Player {
    BOOL _isMutatingQueue;
    // Replacing the audio wrapper's next track discards what it has preloaded,
    // so the player remembers what it sent and only replaces on a change.
    NSURL *_Nullable _audioNextTrackURL;
    QueuedTrack *_Nullable _shownQueuedTrack;
    // Stopping makes the audio wrapper forget the duration, which now
    // playing still shows while stopped.
    NSTimeInterval _currentTrackDuration;
}

+ (NSNotificationName)didChangeNotification
{
    return @"PlayerDidChange";
}

- (instancetype)initWithAudio:(id<Audio>)audio
                   nowPlaying:(id<NowPlaying>)nowPlaying;
{
    self = [super init];
    if (!self) return nil;

    _audio = audio;
    _nowPlaying = nowPlaying;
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
    nowPlaying.onPlay = ^{ [weakSelf play]; };
    nowPlaying.onStop = ^{ [weakSelf stop]; };
    nowPlaying.onBack = ^{ [weakSelf back]; };
    nowPlaying.onNext = ^{ [weakSelf next]; };

    return self;
}

- (instancetype)init;
{
    [self doesNotRecognizeSelector:_cmd];
    return nil;
}

- (nullable Track *)currentTrack
{
    return self.currentQueuedTrack.track;
}

- (nullable QueuedTrack *)currentQueuedTrack
{
    return _queue.queuedTracks.firstObject;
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
    [self updateNowPlaying];
}

- (void)stop
{
    if (_queue.isEmpty || !_isPlaying) {
        return;
    }
    _timeIndex = _audio.playbackPosition;
    [self loadCurrentTrackDuration];
    [self stopAudio];
    [self updateNowPlaying];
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
    [self updateNowPlaying];
}

- (void)next
{
    if (_queue.isEmpty) {
        return;
    }
    _timeIndex = 0;
    [self mutateQueue:^{ [self->_queue removeFirst]; }];
    if (_isPlaying) {
        [self playCurrentTrackOrStop];
    }
    [self updateNowPlaying];
}

- (void)playCurrentTrackOrStop
{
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
    [self updateNowPlaying];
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
    if (_isMutatingQueue) {
        return;
    }
    if (self.currentQueuedTrack != _shownQueuedTrack) {
        [self updateNowPlaying];
    }
    if (_isPlaying) {
        [self syncAudioNextTrack];
    }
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
    [self updateNowPlaying];
}

// Now playing advances the time index by itself, so a tick only updates it
// when the tick brings the duration.
- (void)audioPositionDidChangeTo:(NSTimeInterval)position
{
    if (!_isPlaying) {
        return;
    }
    _timeIndex = position;
    if ([self loadCurrentTrackDuration]) {
        [self updateNowPlaying];
    }
}

- (void)updateNowPlaying
{
    QueuedTrack *queuedTrack = self.currentQueuedTrack;
    if (queuedTrack != _shownQueuedTrack) {
        _shownQueuedTrack = queuedTrack;
        _currentTrackDuration = 0;
    }
    if (!queuedTrack) {
        [_nowPlaying clear];
        return;
    }
    [self loadCurrentTrackDuration];
    Track *track = queuedTrack.track;
    [_nowPlaying showTrackName:track.trackName
                     albumName:track.albumName
                    artistName:track.artistName
                      duration:_currentTrackDuration
                     timeIndex:_timeIndex
                     isPlaying:_isPlaying];
}

// The audio wrapper only knows the duration a moment after playback
// starts. Returns whether a duration arrived that the player did not have.
- (BOOL)loadCurrentTrackDuration
{
    NSTimeInterval duration = _isPlaying ? _audio.currentTrackDuration : 0;
    if (duration <= 0 || duration == _currentTrackDuration) {
        return NO;
    }
    _currentTrackDuration = duration;
    return YES;
}

@end
