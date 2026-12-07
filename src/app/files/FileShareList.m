#import "FileShareList.h"


static BOOL containsSameFileShare(
    NSArray<FileShare *> *fileShares, FileShare *fileShare
)
{
    for (FileShare *other in fileShares) {
        if ([other isSameFileShare:fileShare]) return YES;
    }
    return NO;
}


NSArray<FileShare *> *FileSharesIgnoringInterface(
    NSArray<FileShare *> *fileShares
)
{
    NSMutableArray<FileShare *> *unique = [NSMutableArray new];
    for (FileShare *fileShare in fileShares) {
        if (!containsSameFileShare(unique, fileShare)) {
            [unique addObject:fileShare];
        }
    }
    return unique;
}
