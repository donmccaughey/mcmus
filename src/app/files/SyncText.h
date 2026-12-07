#import <Foundation/Foundation.h>


NS_ASSUME_NONNULL_BEGIN


typedef NS_ENUM(NSInteger, SyncConfirmation) {
    SyncConfirmationNone,
    SyncConfirmationClear,
    SyncConfirmationStopAndClear,
};


SyncConfirmation SyncConfirmationFor(BOOL isPlaying, BOOL queueIsEmpty);

NSUInteger SyncedPercent(NSUInteger subtotal, NSUInteger total);

NSString *SyncingDescription(NSString *fileShareName);
NSString *SyncedDescription(NSUInteger percent, NSString *fileShareName);


NS_ASSUME_NONNULL_END
