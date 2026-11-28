#import <Foundation/Foundation.h>


NS_ASSUME_NONNULL_BEGIN


extern NSErrorDomain const TarballErrorDomain;

typedef NS_ENUM(NSInteger, TarballErrorCode) {
    TarballErrorCodeFinished = 1,
    TarballErrorCodeArchiveFailed,
    TarballErrorCodeFileTooShort,
    TarballErrorCodeUnsafeEntry,
};

NSError *tarballError(TarballErrorCode code, NSString *description);


NS_ASSUME_NONNULL_END
