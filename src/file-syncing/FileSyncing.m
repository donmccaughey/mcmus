#import "FileSyncing.h"

#import "CSV.h"
#import "FileSyncingDelegate.h"
#import "FileSyncingState.h"
#import "FileSystem.h"
#import "Manifest.h"
#import "NSError+FileSyncing.h"
#import "NSURL+FileSyncing.h"
#import "Resolver.h"
#import "ResolverDelegate.h"
#import "TarballReader.h"
#import "TrackMetadata.h"


typedef NS_ENUM(NSInteger, Phase) {
    PhaseReady,
    PhaseResolvingFileShare,
    PhaseGettingManifest,
    PhaseSyncingTracks,
    PhaseDone,
    PhaseFailed,
};


// The file sharing server refuses a seventh simultaneous connection from the
// same client.
static NSUInteger const MaxSimultaneousTasks = 5;


// delegates also run on _serialQueue
@interface FileSyncing (OnSerialQueue
) <NSURLSessionDelegate,
   NSURLSessionDataDelegate,
   NSURLSessionDownloadDelegate,
   NSURLSessionTaskDelegate,
   ResolverDelegate>

- (void)didFailWithError:(NSError *)error;

- (void)didFinishSyncing;

- (void)didGetManifest:(Manifest *)manifest;

- (void)didSyncMoreTracks:(NSUInteger)trackCount;

- (void)getManifest;

- (void)resumePendingDownloads;

- (void)resolveFileShare:(FileShare *)fileShare
             withTimeout:(NSTimeInterval)timeout;

- (NSArray<TrackMetadata *> *)untarTracks:(NSArray<TrackMetadata *> *)tracks
                              fromTarball:(NSURL *)tarball;

- (void)writeLocalManifest;

@end


@implementation FileSyncing {
    NSURL *_musicDir;
    NSURL *_workingDir;
    NSURL *_manifestPath;
    dispatch_queue_serial_t _serialQueue;
    __weak id<FileSyncingDelegate> _delegate;
    dispatch_queue_t _delegateQueue;
    id<DNS> _dns;
    id<Clock> _clock;
    id<FileSystem> _fileSystem;
    NSURLSession *_session;

    // objects below live on _serialQueue
    Resolver *_resolver;
    NSURL *_serverURL;
    NSURLSessionDataTask *_manifestTask;
    NSMutableData *_manifestData;
    FileSyncingState *_state;
    NSMutableArray<NSNumber *> *_pendingTarballIDs;
    NSUInteger _resumedDownloadCount;
}


- (instancetype)initWithMusicDir:(NSURL *)musicDir
                      workingDir:(NSURL *)workingDir
                    manifestPath:(NSURL *)manifestPath
                      clientName:(NSString *)clientName
                     serialQueue:(dispatch_queue_serial_t)serialQueue
                        delegate:(id<FileSyncingDelegate>)delegate
                   delegateQueue:(dispatch_queue_t)delegateQueue
                           clock:(id<Clock>)clock
                             dns:(id<DNS>)dns
                      fileSystem:(id<FileSystem>)fileSystem;
{
    self = [super init];
    if (!self) return nil;

    _musicDir = musicDir;
    _workingDir = workingDir;
    _manifestPath = manifestPath;
    _serialQueue = serialQueue;
    _delegate = delegate;
    _delegateQueue = delegateQueue;
    _dns = dns;
    _clock = clock;
    _fileSystem = fileSystem;
    _state = [[FileSyncingState alloc] initWithLocalManifestPath:manifestPath
                                                   andFileSystem:fileSystem];

    NSOperationQueue *serialOperationQueue = [NSOperationQueue new];
    serialOperationQueue.underlyingQueue = _serialQueue;
    NSURLSessionConfiguration *configuration =
        NSURLSessionConfiguration.defaultSessionConfiguration;
    configuration.HTTPMaximumConnectionsPerHost = MaxSimultaneousTasks;
    configuration.HTTPAdditionalHeaders = @{@"User-Agent": clientName};
    _session = [NSURLSession sessionWithConfiguration:configuration
                                             delegate:self
                                        delegateQueue:serialOperationQueue];

    return self;
}


- (instancetype)init;
{
    [self doesNotRecognizeSelector:_cmd];
    return nil;
}


- (void)dealloc;
{
    [_session finishTasksAndInvalidate];
}


- (Manifest *)localManifest;
{
    return _state.localManifest;
}


- (nullable Manifest *)serverManifest;
{
    return _state.serverManifest;
}


- (void)syncWithFileShare:(FileShare *)fileShare;
{
    NSLog(@"music dir: '%@'", _musicDir);
    NSLog(@"work dir: '%@'", _workingDir);
    NSLog(@"manifest: '%@'", _manifestPath);
    // TODO: validate local manifest against music dir
    dispatch_async(_serialQueue, ^{
        [self resolveFileShare:fileShare withTimeout:3.0];
    });
}


#pragma mark OnSerialQueue


- (void)didFailWithError:(NSError *)error;
{
    dispatch_assert_queue(_serialQueue);

    dispatch_async(_delegateQueue, ^{
        [self->_delegate fileSyncing:self didFailWithError:error];
    });
}


- (void)didFinishSyncing;
{
    dispatch_async(_delegateQueue, ^{
        [self->_delegate fileSyncing:self
                       didSyncTracks:self->_state.modifiedTracksTotal];
    });
}


- (void)didGetManifest:(Manifest *)manifest;
{
    dispatch_assert_queue(_serialQueue);

    dispatch_async(_delegateQueue, ^{
        [self->_delegate fileSyncing:self didGetManifest:manifest];
    });

    [_state updateWithServerManifest:manifest];

    dispatch_async(_delegateQueue, ^{
        [self->_delegate fileSyncing:self
                      willSyncTracks:self->_state.modifiedTracksTotal];
    });

    for (TrackMetadata *trackMetadata in _state.removedTracks) {
        NSURL *track = [NSURL fileURLWithPath:trackMetadata.relativePath
                                relativeToURL:_musicDir];
        NSError *error;
        BOOL removed = [_fileSystem removeItemAtURL:track error:&error];
        if (removed) {
            [_state.localManifest
                removeTrackWithRelativePath:trackMetadata.relativePath];
        } else {
            NSLog(
                @"Unable to remove track '%@': %@",
                trackMetadata.relativePath,
                error
            );
        }
    }
    [self writeLocalManifest];
    [self didSyncMoreTracks:_state.removedTracks.count];

    // Syncing otherwise finishes when the last tarball has downloaded.
    if (!_state.tarballs.count) {
        [self didFinishSyncing];
        return;
    }

    NSArray<NSNumber *> *tarballIDs =
        [_state.tarballs.allKeys sortedArrayUsingSelector:@selector(compare:)];
    _pendingTarballIDs = [tarballIDs mutableCopy];
    [self resumePendingDownloads];

    // TODO: write _state to working dir
}


// A resumed task's request timeout runs even while the task waits for one of
// the session's connections, so a task resumed before a connection is free
// for it can time out without ever reaching the server.
- (void)resumePendingDownloads;
{
    dispatch_assert_queue(_serialQueue);

    while (_pendingTarballIDs.count
           && _resumedDownloadCount < MaxSimultaneousTasks)
    {
        NSNumber *tarballID = _pendingTarballIDs.firstObject;
        [_pendingTarballIDs removeObjectAtIndex:0];
        [self resumeDownloadOfTarballWithID:tarballID];
    }
}


- (void)resumeDownloadOfTarballWithID:(NSNumber *)tarballID;
{
    NSURLRequest *request = [self requestForTarball:_state.tarballs[tarballID]];
    NSURLSessionDownloadTask *task = [_session downloadTaskWithRequest:request];
    task.taskDescription = tarballID.stringValue;
    [task resume];
    ++_resumedDownloadCount;
}


- (NSURLRequest *)requestForTarball:(NSArray<TrackMetadata *> *)tarball;
{
    NSMutableArray<NSArray<NSString *> *> *records =
        [[NSMutableArray alloc] initWithCapacity:tarball.count + 1];
    [records addObject:@[@"path"]];
    for (TrackMetadata *trackMetadata in tarball) {
        NSArray<NSString *> *record = @[trackMetadata.relativePath];
        [records addObject:record];
    }

    NSMutableURLRequest *request =
        [[NSMutableURLRequest alloc] initWithURL:_serverURL.filesURL];
    request.HTTPMethod = @"POST";
    [request setValue:@"text/csv;charset=UTF-8"
        forHTTPHeaderField:@"Content-Type"];
    request.HTTPBody = generateCSV(records);
    NSAssert(request.HTTPBody, @"Expected tarball to be valid CSV");
    return request;
}


- (void)didSyncMoreTracks:(NSUInteger)trackCount;
{
    if (!trackCount) return;

    _state.modifiedTracksSubtotal = _state.modifiedTracksSubtotal + trackCount;
    dispatch_async(_delegateQueue, ^{
        [self->_delegate fileSyncing:self
                     didSyncSubtotal:self->_state.modifiedTracksSubtotal
                       ofTotalTracks:self->_state.modifiedTracksTotal];
    });
}


- (void)getManifest;
{
    dispatch_assert_queue(_serialQueue);

    // TODO: use status enum instead to check this condition
    // TODO: get rid of _manifestTask when status enum is in place
    NSAssert(!_manifestTask, @"Expected only one active manifest request");

    _manifestData = [NSMutableData new];
    _manifestTask = [_session dataTaskWithURL:_serverURL.manifestURL];
    _manifestTask.taskDescription = @"manifest";
    [_manifestTask resume];
}


- (void)resolveFileShare:(FileShare *)fileShare
             withTimeout:(NSTimeInterval)timeout;
{
    dispatch_assert_queue(_serialQueue);

    NSAssert(!self->_resolver, @"Expected only one active Resolver");
    self->_resolver = [[Resolver alloc] initWithFileShare:fileShare
                                              serialQueue:self->_serialQueue
                                                  timeout:timeout
                                                 delegate:self
                                            delegateQueue:self->_serialQueue
                                                      dns:self->_dns
                                                    clock:self->_clock];
    [self->_resolver start];
}


// A track that fails to extract is left out, so it stays out of the local
// manifest and the next sync downloads it again.
- (NSArray<TrackMetadata *> *)untarTracks:(NSArray<TrackMetadata *> *)tracks
                              fromTarball:(NSURL *)tarball;
{
    dispatch_assert_queue(_serialQueue);

    TarballReader *reader = [[TarballReader alloc] initWithTarball:tarball
                                                     baseDirectory:_musicDir
                                                        fileSystem:_fileSystem];
    NSError *error;
    if (![reader extractAndReturnError:&error]) {
        NSLog(@"Failed to untar '%@': %@", tarball.path, error);
    }

    NSSet<NSString *> *extractedPaths =
        [NSSet setWithArray:reader.extractedPaths];
    NSPredicate *wasExtracted = [NSPredicate
        predicateWithBlock:^BOOL(TrackMetadata *track, NSDictionary *bindings) {
            return [extractedPaths containsObject:track.relativePath];
        }];
    return [tracks filteredArrayUsingPredicate:wasExtracted];
}


- (void)writeLocalManifest;
{
    NSData *localManifestCSV = _state.localManifest.csv;
    NSError *error;
    BOOL wrote = [_fileSystem writeData:localManifestCSV
                                 toFile:_manifestPath
                                  error:&error];
    if (!wrote) [self didFailWithError:error];
}


#pragma mark NSURLSessionDelegate


- (void)URLSession:(NSURLSession *)session
    didBecomeInvalidWithError:(NSError *)error;
{
    dispatch_assert_queue(_serialQueue);

    // TODO: determine how to handle this
    NSLog(@"URL session failed: %@", error);
}


#pragma mark NSURLSessionDataDelegate


- (void)URLSession:(NSURLSession *)session
          dataTask:(NSURLSessionDataTask *)dataTask
    didReceiveData:(NSData *)data;
{
    dispatch_assert_queue(_serialQueue);

    NSAssert(
        [@"manifest" isEqualToString:dataTask.taskDescription],
        @"Expected 'manifest' data task"
    );
    NSAssert(_manifestData, @"Expected _manifestData");
    [_manifestData appendData:data];
}


#pragma mark NSURLSessionDownloadDelegate


- (void)URLSession:(NSURLSession *)session
                 downloadTask:(NSURLSessionDownloadTask *)downloadTask
    didFinishDownloadingToURL:(NSURL *)location;
{
    dispatch_assert_queue(_serialQueue);

    NSNumber *tarballID = @(downloadTask.taskDescription.intValue);
    if (!tarballID.intValue) {
        NSLog(
            @"Invalid tarball ID for download task '%@'",
            downloadTask.taskDescription
        );
        return;
    }

    NSArray<TrackMetadata *> *tarball = _state.tarballs[tarballID];
    if (!tarball) {
        NSLog(
            @"Missing tarball ID for download task %@",
            downloadTask.taskDescription
        );
        return;
    }

    // A failed request also downloads a file, holding the server's error
    // message; `URLSession:task:didCompleteWithError:` reports the failure.
    NSHTTPURLResponse *httpResponse =
        (NSHTTPURLResponse *)downloadTask.response;
    if (200 != httpResponse.statusCode) return;

    // The session deletes `location` when this method returns.
    NSArray<TrackMetadata *> *untarredTracks = [self untarTracks:tarball
                                                     fromTarball:location];
    [_state.localManifest addOrReplaceTracksFromArray:untarredTracks];
    [_state.tarballs removeObjectForKey:tarballID];
    [self writeLocalManifest];
    [self didSyncMoreTracks:tarball.count];

    if (_state.tarballs.count) {
        // TODO: write _state to working dir
    } else {
        [self didFinishSyncing];
    }
}


#pragma mark NSURLSessionTaskDelegate


- (void)URLSession:(NSURLSession *)session
                    task:(NSURLSessionTask *)task
    didCompleteWithError:(NSError *)error;
{
    dispatch_assert_queue(_serialQueue);

    BOOL isManifestTask = [@"manifest" isEqualToString:task.taskDescription];
    if (isManifestTask) {
        _manifestTask = nil;
    } else {
        --_resumedDownloadCount;
        [self resumePendingDownloads];
    }

    if (error) {
        [self didFailWithError:error];
        return;
    }

    NSHTTPURLResponse *httpResponse = (NSHTTPURLResponse *)task.response;
    if (200 != httpResponse.statusCode) {
        NSError *httpError = [NSError httpStatusErrorForResponse:httpResponse];
        [self didFailWithError:httpError];
        return;
    }

    if (!isManifestTask) return;
    NSError *parseError;
    Manifest *manifest = [[Manifest alloc] initWithCSV:_manifestData
                                                 error:&parseError];
    if (!manifest) {
        [self didFailWithError:parseError];
        return;
    }

    [self didGetManifest:manifest];
}


#pragma mark ResolverDelegate


- (void)didResolveFileShare:(FileShare *)fileShare withURL:(NSURL *)url;
{
    dispatch_assert_queue(_serialQueue);

    dispatch_async(_delegateQueue, ^{
        [self->_delegate fileSyncing:self
                 didResolveFileShare:fileShare
                               toURL:url];
    });
    _resolver = nil;

    _serverURL = url;
    [self getManifest];
}


- (void)didFailToResolveFileShare:(FileShare *)fileShare
                        withError:(NSError *)error;
{
    dispatch_assert_queue(_serialQueue);

    [self didFailWithError:error];
    _resolver = nil;
}


@end
