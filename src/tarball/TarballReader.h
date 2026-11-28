#import <Foundation/Foundation.h>

#import "TarballError.h"

@protocol FileSystem;


NS_ASSUME_NONNULL_BEGIN


// Extracts the regular files of a tar file into a directory, stopping at the
// first entry that fails.
@interface TarballReader : NSObject

@property (nonatomic, readonly) NSURL *tarball;
@property (nonatomic, readonly) NSURL *baseDirectory;
@property (nonatomic, readonly) id<FileSystem> fileSystem;

// Relative paths of the files written by the last extraction, in the order of
// the tar file. After a failure these are the files written before it.
@property (nonatomic, readonly, copy) NSArray<NSString *> *extractedPaths;

- (instancetype)initWithTarball:(NSURL *)tarball
                  baseDirectory:(NSURL *)baseDirectory
                     fileSystem:(id<FileSystem>)fileSystem
    NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;

- (BOOL)extractAndReturnError:(NSError **)error;

@end


NS_ASSUME_NONNULL_END
