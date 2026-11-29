#import <Foundation/Foundation.h>


@class FileShare;
@class FileSyncing;
@class Manifest;


@protocol FileSyncingDelegate <NSObject>

- (void)fileSyncing:(FileSyncing *)fileSyncing
    didSyncSubtotal:(NSUInteger)subtotal
      ofTotalTracks:(NSUInteger)total;

- (void)fileSyncing:(FileSyncing *)fileSyncing didSyncTracks:(NSUInteger)total;

- (void)fileSyncing:(FileSyncing *)fileSyncing willSyncTracks:(NSUInteger)total;

- (void)fileSyncing:(FileSyncing *)fileSyncing
    didResolveFileShare:(FileShare *)fileShare
                  toURL:(NSURL *)url;

- (void)fileSyncing:(FileSyncing *)fileSyncing
     didGetManifest:(Manifest *)manifest;

- (void)fileSyncing:(FileSyncing *)fileSyncing
    didFailWithError:(NSError *)error;

@end
