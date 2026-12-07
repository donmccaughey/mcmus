#import <Foundation/Foundation.h>

#import "FileShare.h"


NS_ASSUME_NONNULL_BEGIN


// Keeps the first of the file shares that differ only by interface index,
// as a server reachable on several interfaces is found once per interface.
NSArray<FileShare *> *FileSharesIgnoringInterface(
    NSArray<FileShare *> *fileShares
);


NS_ASSUME_NONNULL_END
