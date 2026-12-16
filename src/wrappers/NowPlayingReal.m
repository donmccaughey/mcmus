#import "NowPlayingReal.h"

#import <MediaPlayer/MediaPlayer.h>

typedef void (^Send)(NowPlayingReal *nowPlaying);

@implementation NowPlayingReal {
    NSMutableArray<MPRemoteCommand *> *_commands;
    NSMutableArray<id> *_commandTargets;
    BOOL _isShowing;
    BOOL _isPlaying;
}

@synthesize onPlay = _onPlay;
@synthesize onStop = _onStop;
@synthesize onBack = _onBack;
@synthesize onNext = _onNext;

- (instancetype)init
{
    self = [super init];
    if (self) {
        _commands = [NSMutableArray array];
        _commandTargets = [NSMutableArray array];
        [self handleCommands];
        [self enableCommands:NO];
    }
    return self;
}

// The app's one instance lives as long as the app, so this never runs
// there.
- (void)dealloc
{
    [_commands enumerateObjectsUsingBlock:^(
                   MPRemoteCommand *command, NSUInteger index, BOOL *stop
    ) { [command removeTarget:self->_commandTargets[index]]; }];
}

- (void)showTrackName:(NSString *)trackName
            albumName:(NSString *)albumName
           artistName:(NSString *)artistName
             duration:(NSTimeInterval)duration
            timeIndex:(NSTimeInterval)timeIndex
            isPlaying:(BOOL)isPlaying
{
    NSMutableDictionary<NSString *, id> *info = [@{
        MPMediaItemPropertyTitle: trackName,
        MPMediaItemPropertyAlbumTitle: albumName,
        MPMediaItemPropertyArtist: artistName,
        MPNowPlayingInfoPropertyMediaType: @(MPNowPlayingInfoMediaTypeAudio),
        MPNowPlayingInfoPropertyElapsedPlaybackTime: @(timeIndex),
        MPNowPlayingInfoPropertyPlaybackRate: @(isPlaying ? 1.0 : 0.0),
    } mutableCopy];
    if (duration > 0) {
        info[MPMediaItemPropertyPlaybackDuration] = @(duration);
    }
    _isShowing = YES;
    _isPlaying = isPlaying;
    MPNowPlayingInfoCenter.defaultCenter.nowPlayingInfo = info;
    [self reportPlaybackState:isPlaying ? MPNowPlayingPlaybackStatePlaying
                                        : MPNowPlayingPlaybackStatePaused];
    [self enableCommands:YES];
}

- (void)clear
{
    _isShowing = NO;
    _isPlaying = NO;
    MPNowPlayingInfoCenter.defaultCenter.nowPlayingInfo = nil;
    [self reportPlaybackState:MPNowPlayingPlaybackStateStopped];
    [self enableCommands:NO];
}

// macOS has no audio session to tell the system whether the app is
// playing; iOS takes the state from the audio session and ignores this.
- (void)reportPlaybackState:(MPNowPlayingPlaybackState)playbackState
{
    MPNowPlayingInfoCenter.defaultCenter.playbackState = playbackState;
}

- (void)enableCommands:(BOOL)isEnabled
{
    for (MPRemoteCommand *command in _commands) {
        command.enabled = isEnabled;
    }
}

// Commands with no handler, such as changing the playback position, stay
// unavailable in the system's controls.
- (void)handleCommands
{
    MPRemoteCommandCenter *center = MPRemoteCommandCenter.sharedCommandCenter;
    [self handle:center.playCommand
            with:^(NowPlayingReal *nowPlaying) { [nowPlaying play]; }];
    [self handle:center.pauseCommand
            with:^(NowPlayingReal *nowPlaying) { [nowPlaying stop]; }];
    [self handle:center.stopCommand
            with:^(NowPlayingReal *nowPlaying) { [nowPlaying stop]; }];
    [self handle:center.togglePlayPauseCommand
            with:^(NowPlayingReal *nowPlaying) { [nowPlaying toggle]; }];
    [self handle:center.previousTrackCommand
            with:^(NowPlayingReal *nowPlaying) { [nowPlaying back]; }];
    [self handle:center.nextTrackCommand
            with:^(NowPlayingReal *nowPlaying) { [nowPlaying next]; }];
}

- (void)handle:(MPRemoteCommand *)command with:(Send)send
{
    __weak typeof(self) weakSelf = self;
    id target = [command addTargetWithHandler:^(MPRemoteCommandEvent *event) {
        return [weakSelf perform:send];
    }];
    [_commands addObject:command];
    [_commandTargets addObject:target];
}

// The handler has to answer at once, so a command that arrives off the
// main thread is reported as handled before it is.
- (MPRemoteCommandHandlerStatus)perform:(Send)send
{
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self perform:send]; });
        return MPRemoteCommandHandlerStatusSuccess;
    }
    if (!_isShowing) {
        return MPRemoteCommandHandlerStatusNoActionableNowPlayingItem;
    }
    send(self);
    return MPRemoteCommandHandlerStatusSuccess;
}

- (void)play
{
    if (_onPlay) {
        _onPlay();
    }
}

- (void)stop
{
    if (_onStop) {
        _onStop();
    }
}

- (void)toggle
{
    if (_isPlaying) {
        [self stop];
    } else {
        [self play];
    }
}

- (void)back
{
    if (_onBack) {
        _onBack();
    }
}

- (void)next
{
    if (_onNext) {
        _onNext();
    }
}

@end
