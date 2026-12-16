#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// The system's display of the current track and its remote controls: the
// lock screen, Control Center, media keys and headset buttons.
@protocol NowPlaying <NSObject>

// The system has no stop that keeps the track, so its pause arrives as
// onStop, and its play/pause toggle as whichever of the two applies.
@property (nonatomic, copy, nullable) void (^onPlay)(void);
@property (nonatomic, copy, nullable) void (^onStop)(void);
@property (nonatomic, copy, nullable) void (^onBack)(void);
@property (nonatomic, copy, nullable) void (^onNext)(void);

// A duration of zero means the duration is not known yet. While playing,
// the system advances the time index by itself.
- (void)showTrackName:(NSString *)trackName
            albumName:(NSString *)albumName
           artistName:(NSString *)artistName
             duration:(NSTimeInterval)duration
            timeIndex:(NSTimeInterval)timeIndex
            isPlaying:(BOOL)isPlaying;
- (void)clear;

@end

NS_ASSUME_NONNULL_END
