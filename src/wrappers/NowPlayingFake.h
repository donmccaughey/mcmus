#import <Foundation/Foundation.h>

#import "NowPlaying.h"

NS_ASSUME_NONNULL_BEGIN

@interface NowPlayingFake : NSObject <NowPlaying>

@property (nonatomic, readonly) BOOL isShowing;
@property (nonatomic, readonly, copy, nullable) NSString *trackName;
@property (nonatomic, readonly, copy, nullable) NSString *albumName;
@property (nonatomic, readonly, copy, nullable) NSString *artistName;
@property (nonatomic, readonly) NSTimeInterval duration;
@property (nonatomic, readonly) NSTimeInterval timeIndex;
@property (nonatomic, readonly) BOOL isPlaying;
@property (nonatomic, readonly) NSUInteger showCount;
@property (nonatomic, readonly) NSUInteger clearCount;

- (void)sendPlay;
- (void)sendStop;
- (void)sendBack;
- (void)sendNext;

@end

NS_ASSUME_NONNULL_END
