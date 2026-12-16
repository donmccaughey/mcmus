#import <Foundation/Foundation.h>

#import "NowPlaying.h"

NS_ASSUME_NONNULL_BEGIN

@interface NowPlayingReal : NSObject <NowPlaying>

- (instancetype)init NS_DESIGNATED_INITIALIZER;

@end

NS_ASSUME_NONNULL_END
