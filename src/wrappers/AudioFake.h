#import <Foundation/Foundation.h>

#import "Audio.h"
#import "AudioFakeCall.h"

NS_ASSUME_NONNULL_BEGIN

@interface AudioFake : NSObject <Audio>

@property (nonatomic, readonly, copy) NSArray<AudioFakeCall *> *calls;
@property (nonatomic) NSTimeInterval playbackPosition;
@property (nonatomic) NSTimeInterval currentTrackDuration;

- (void)clearCalls;
- (void)finishCurrentTrack;
- (void)reportPosition:(NSTimeInterval)position;
- (void)systemPause;
- (void)systemResume;

@end

NS_ASSUME_NONNULL_END
