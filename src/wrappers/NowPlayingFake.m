#import "NowPlayingFake.h"

@implementation NowPlayingFake

@synthesize onPlay = _onPlay;
@synthesize onStop = _onStop;
@synthesize onBack = _onBack;
@synthesize onNext = _onNext;

- (void)showTrackName:(NSString *)trackName
            albumName:(NSString *)albumName
           artistName:(NSString *)artistName
             duration:(NSTimeInterval)duration
            timeIndex:(NSTimeInterval)timeIndex
            isPlaying:(BOOL)isPlaying
{
    _isShowing = YES;
    _trackName = [trackName copy];
    _albumName = [albumName copy];
    _artistName = [artistName copy];
    _duration = duration;
    _timeIndex = timeIndex;
    _isPlaying = isPlaying;
    _showCount += 1;
}

- (void)clear
{
    _isShowing = NO;
    _trackName = nil;
    _albumName = nil;
    _artistName = nil;
    _duration = 0;
    _timeIndex = 0;
    _isPlaying = NO;
    _clearCount += 1;
}

- (void)sendPlay
{
    if (_onPlay) {
        _onPlay();
    }
}

- (void)sendStop
{
    if (_onStop) {
        _onStop();
    }
}

- (void)sendBack
{
    if (_onBack) {
        _onBack();
    }
}

- (void)sendNext
{
    if (_onNext) {
        _onNext();
    }
}

@end
