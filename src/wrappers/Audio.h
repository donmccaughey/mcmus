#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@protocol Audio <NSObject>

@property (nonatomic, readonly) NSTimeInterval playbackPosition;
// Zero until the audio library has loaded the current track.
@property (nonatomic, readonly) NSTimeInterval currentTrackDuration;
@property (nonatomic, copy, nullable) void (^onTrackFinished)(void);
@property (nonatomic, copy, nullable) void (^onPlaybackPositionChanged)
    (NSTimeInterval position);
// Playback the system paused stays paused after -stop, so the system can
// resume it; a resume is reported with the wrapper stopped, to be answered
// with -play:from:thenPlay:.
@property (nonatomic, copy, nullable) void (^onSystemPaused)(void);
@property (nonatomic, copy, nullable) void (^onSystemResumed)(void);

- (void)play:(NSURL *)trackURL
        from:(NSTimeInterval)timeIndex
    thenPlay:(nullable NSURL *)nextTrackURL;
- (void)replaceNextTrackWith:(nullable NSURL *)nextTrackURL;
- (void)stop;

@end

NS_ASSUME_NONNULL_END
