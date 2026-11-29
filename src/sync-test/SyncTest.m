#import "SyncTest.h"

#import <net/if.h>

#import "FileShare.h"
#import "FileShareFinder.h"
#import "FileShareFinderDelegate.h"
#import "FileShareSelection.h"
#import "FileSyncing.h"
#import "FileSyncingDelegate.h"
#import "Manifest.h"


static void printFileShares(NSArray<FileShare *> *fileShares);
static FileShare *listedFileShareOrExit(NSArray<FileShare *> *fileShares);
static FileShare *fileShareNamedOrExit(
    NSArray<FileShare *> *fileShares, NSString *shareName
);


@interface SyncTest () <FileShareFinderDelegate, FileSyncingDelegate>
@end


@implementation SyncTest {
    NSURL *_musicDir;
    NSURL *_workingDir;
    NSURL *_manifestPath;
    NSString *_shareName;
    dispatch_queue_serial_t _serialQueue;
    id<Clock> _clock;
    id<DNS> _dns;
    id<FileSystem> _fileSystem;

    FileShareFinder *_fileShareFinder;
    FileSyncing *_fileSyncing;
    BOOL _hasOpenProgressLine;
}


- (instancetype)initWithMusicDir:(NSURL *)musicDir
                      workingDir:(NSURL *)workingDir
                    manifestPath:(NSURL *)manifestPath
                       shareName:(nullable NSString *)shareName
                     serialQueue:(dispatch_queue_serial_t)serialQueue
                           clock:(id<Clock>)clock
                             dns:(id<DNS>)dns
                      fileSystem:(id<FileSystem>)fileSystem;
{
    self = [super init];
    if (!self) return nil;

    _musicDir = musicDir;
    _workingDir = workingDir;
    _manifestPath = manifestPath;
    _shareName = [shareName copy];

    _clock = clock;
    _dns = dns;
    _fileSystem = fileSystem;
    _serialQueue = serialQueue;

    return self;
}


- (instancetype)init;
{
    [self doesNotRecognizeSelector:_cmd];
    return nil;
}


- (void)run;
{
    _fileShareFinder =
        [[FileShareFinder alloc] initWithTimeout:3
                                     serialQueue:_serialQueue
                                        delegate:self
                                   delegateQueue:dispatch_get_main_queue()
                                             dns:_dns
                                           clock:_clock];
    [_fileShareFinder start];
}


#pragma BrowserDelegate


- (void)didFindFileShares:(NSArray<FileShare *> *)fileShares;
{
    if (!fileShares.count) {
        printf("No file sharing servers found.\n");
        exit(EXIT_SUCCESS);
    }

    _fileShareFinder = nil;

    FileShare *fileShare = _shareName
        ? fileShareNamedOrExit(fileShares, _shareName)
        : listedFileShareOrExit(fileShares);
    printf("Syncing with \"%s\".\n", fileShare.serviceName.UTF8String);

    _fileSyncing =
        [[FileSyncing alloc] initWithMusicDir:_musicDir
                                   workingDir:_workingDir
                                 manifestPath:_manifestPath
                                   clientName:@"sync-test"
                                  serialQueue:_serialQueue
                                     delegate:self
                                delegateQueue:dispatch_get_main_queue()
                                        clock:_clock
                                          dns:_dns
                                   fileSystem:_fileSystem];
    printf(
        "Local manifest contains %lu track(s)\n",
        (unsigned long)_fileSyncing.localManifest.trackCount
    );

    [_fileSyncing syncWithFileShare:fileShare];
}


- (void)didFailToBrowseWithError:(NSError *)error;
{
    dispatch_assert_queue(_serialQueue);

    fprintf(
        stderr,
        "sync-test: finding file shares failed with error %li\n",
        error.code
    );
    exit(EXIT_FAILURE);
}


#pragma FileSyncingDelegate


- (void)fileSyncing:(FileSyncing *)fileSyncing
    didSyncSubtotal:(NSUInteger)subtotal
      ofTotalTracks:(NSUInteger)total;
{
    if (!total) return;

    // The carriage return overwrites the previous progress message, which is
    // never longer than this one because the percentage only grows.
    printf("\rSynced %lu%%", subtotal * 100 / total);
    fflush(stdout);
    _hasOpenProgressLine = YES;
}


- (void)closeProgressLine;
{
    if (!_hasOpenProgressLine) return;

    printf("\n");
    fflush(stdout);
    _hasOpenProgressLine = NO;
}


- (void)fileSyncing:(FileSyncing *)fileSyncing
      didSyncTracks:(NSUInteger)modifiedTrackCount;
{
    [self closeProgressLine];
    printf("%lu track(s) synced.\n", modifiedTrackCount);
    exit(EXIT_SUCCESS);
}


- (void)fileSyncing:(FileSyncing *)fileSyncing
     willSyncTracks:(NSUInteger)modifiedTrackCount;
{
    if (modifiedTrackCount) {
        printf("Will sync %lu track(s).\n", modifiedTrackCount);
    } else {
        printf("Music library is up-to-date.\n");
    }
}


- (void)fileSyncing:(FileSyncing *)fileSyncing
    didResolveFileShare:(FileShare *)fileShare
                  toURL:(NSURL *)url;
{
    printf("File sharing URL: %s.\n", url.description.UTF8String);
}


- (void)fileSyncing:(FileSyncing *)fileSyncing
     didGetManifest:(Manifest *)manifest;
{
    printf(
        "Server manifest contains %lu track(s)\n",
        (unsigned long)manifest.trackCount
    );
}


- (void)fileSyncing:(FileSyncing *)fileSyncing
    didFailWithError:(NSError *)error;
{
    [self closeProgressLine];
    fprintf(
        stderr,
        "sync-test: syncing failed with error %s %li\n",
        error.domain.UTF8String,
        error.code
    );
    exit(EXIT_FAILURE);
}


@end


static const char *interfaceName(NSUInteger interfaceIndex, char *buffer)
{
    return if_indextoname((unsigned)interfaceIndex, buffer) ?: "unknown";
}


static void printFileShares(NSArray<FileShare *> *fileShares)
{
    char nameBuffer[IF_NAMESIZE];
    for (NSUInteger i = 0; i < fileShares.count; ++i) {
        FileShare *fileShare = [fileShares objectAtIndex:i];
        printf(
            "%lu: name=\"%s\" type=%s domain=%s interface=%u (%s)\n",
            i + 1,
            fileShare.serviceName.UTF8String,
            fileShare.serviceType.UTF8String,
            fileShare.domain.UTF8String,
            (unsigned)fileShare.interfaceIndex,
            interfaceName(fileShare.interfaceIndex, nameBuffer)
        );
    }
}


// Returns an empty string for a line that is not UTF-8, so that only end of
// input reads as nil.
static NSString *_Nullable readLine(void)
{
    char *line = NULL;
    size_t capacity = 0;
    ssize_t length = getline(&line, &capacity, stdin);
    NSString *string =
        length < 0 ? nil : [NSString stringWithUTF8String:line] ?: @"";
    free(line);
    return string;
}


// Blocks the main queue while waiting for an answer. Nothing else is due
// there: FileSyncing works on its own queue and is idle between finding and
// resolving.
static FileShare *promptForFileShareOrExit(NSArray<FileShare *> *fileShares)
{
    for (;;) {
        printf(
            "Select a file share (1-%lu), or q to cancel: ", fileShares.count
        );
        fflush(stdout);

        NSString *answer = readLine();
        BOOL isEndOfInput = !answer;
        FileShareSelection selection =
            parse_file_share_selection(answer, fileShares.count);
        switch (selection.kind) {
        case FileShareSelectionKindSelected:
            return [fileShares objectAtIndex:selection.index];
        case FileShareSelectionKindCancelled:
            if (isEndOfInput) printf("\n");
            printf("Cancelled.\n");
            exit(EXIT_SUCCESS);
        case FileShareSelectionKindInvalid: break;
        }
    }
}


static FileShare *listedFileShareOrExit(NSArray<FileShare *> *fileShares)
{
    printFileShares(fileShares);
    return fileShares.count == 1 ? fileShares.firstObject
                                 : promptForFileShareOrExit(fileShares);
}


static FileShare *fileShareNamedOrExit(
    NSArray<FileShare *> *fileShares, NSString *shareName
)
{
    FileShare *fileShare = first_file_share_named(fileShares, shareName);
    if (!fileShare) {
        fprintf(stderr, "No file share matches %s.\n", shareName.UTF8String);
        exit(EXIT_FAILURE);
    }
    return fileShare;
}
