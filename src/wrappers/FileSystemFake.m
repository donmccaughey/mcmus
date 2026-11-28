#import "FileSystemFake.h"

NSErrorDomain const FileSystemFakeErrorDomain = @"FileSystemFakeErrorDomain";

static NSError *operationFailed(NSString *path)
{
    return [NSError errorWithDomain:FileSystemFakeErrorDomain
                               code:FileSystemFakeErrorCodeOperationFailed
                           userInfo:@{NSFilePathErrorKey: path}];
}

static void fail(NSString *path, NSError **error)
{
    if (error) {
        *error = operationFailed(path);
    }
}

@implementation FileSystemFakeEntry

- (instancetype)initWithPath:(NSString *)path
                        kind:(FileSystemFakeKind)kind
               localizedName:(nullable NSString *)localizedName
                        size:(unsigned long long)size
                       mtime:(time_t)mtime
                    contents:(nullable NSData *)contents;
{
    self = [super init];
    if (!self) return nil;

    _path = [path copy];
    _kind = kind;
    _localizedName = [localizedName copy];
    _size = size;
    _mtime = mtime;
    _contents = [contents copy];

    return self;
}

- (instancetype)initWithPath:(NSString *)path
                        kind:(FileSystemFakeKind)kind
               localizedName:(nullable NSString *)localizedName
                        size:(unsigned long long)size;
{
    return [self initWithPath:path
                         kind:kind
                localizedName:localizedName
                         size:size
                        mtime:0
                     contents:nil];
}

- (instancetype)initWithPath:(NSString *)path
                        kind:(FileSystemFakeKind)kind
               localizedName:(nullable NSString *)localizedName;
{
    return [self initWithPath:path
                         kind:kind
                localizedName:localizedName
                         size:0];
}

@end

@interface FileReaderFake : NSObject <FileReader>

- (instancetype)initWithContents:(NSData *)contents
                           error:(nullable NSError *)error;

@end

@implementation FileReaderFake {
    NSData *_contents;
    NSError *_error;
    NSUInteger _offset;
}

- (instancetype)initWithContents:(NSData *)contents
                           error:(nullable NSError *)error;
{
    self = [super init];
    if (!self) return nil;

    _contents = contents;
    _error = error;

    return self;
}

- (NSInteger)readInto:(void *)buffer
               length:(size_t)length
                error:(NSError **)error;
{
    if (_error) {
        if (error) *error = _error;
        return -1;
    }
    NSUInteger count = MIN(length, _contents.length - _offset);
    [_contents getBytes:buffer range:NSMakeRange(_offset, count)];
    _offset += count;
    return (NSInteger)count;
}

- (void)close;
{
}

@end

@interface FileWriterFake : NSObject <FileWriter>

- (instancetype
)initWithPath:(NSString *)path
    writtenFiles:(NSMutableDictionary<NSString *, NSData *> *)writtenFiles
           error:(nullable NSError *)error;

@end

@implementation FileWriterFake {
    NSString *_path;
    NSMutableDictionary<NSString *, NSData *> *_writtenFiles;
    NSError *_error;
    NSMutableData *_contents;
}

- (instancetype
)initWithPath:(NSString *)path
    writtenFiles:(NSMutableDictionary<NSString *, NSData *> *)writtenFiles
           error:(nullable NSError *)error;
{
    self = [super init];
    if (!self) return nil;

    _path = [path copy];
    _writtenFiles = writtenFiles;
    _error = error;
    _contents = [NSMutableData data];

    return self;
}

- (BOOL)writeBytes:(const void *)bytes
            length:(size_t)length
             error:(NSError **)error;
{
    if (_error) {
        if (error) *error = _error;
        return NO;
    }
    [_contents appendBytes:bytes length:length];
    return YES;
}

- (BOOL)closeAndReturnError:(NSError **)error;
{
    _writtenFiles[_path] = [_contents copy];
    return YES;
}

@end

@implementation FileSystemFake {
    NSMutableArray<FileSystemFakeEntry *> *_entries;
    NSMutableArray<NSString *> *_bookmarked;
    NSMutableArray<NSString *> *_started;
    NSMutableArray<NSString *> *_stopped;
    NSMutableArray<NSString *> *_clonedSources;
    NSMutableArray<NSString *> *_clonedDestinations;
    NSMutableArray<NSString *> *_createdDirectories;
    NSMutableDictionary<NSString *, NSData *> *_writtenFiles;
    NSMutableArray<NSString *> *_removedPaths;
}

- (instancetype)init
{
    self = [super init];
    if (self) {
        _entries = [NSMutableArray array];
        _unlistableDirectories = [NSSet set];
        _unreadableEntries = [NSSet set];
        _unsizeableFiles = [NSSet set];
        _unreadableFiles = [NSSet set];
        _unreadableAfterOpenFiles = [NSSet set];
        _unwritableFiles = [NSSet set];
        _unwritableAfterOpenFiles = [NSSet set];
        _uncreatableDirectories = [NSSet set];
        _unbookmarkablePaths = [NSSet set];
        _unresolvableBookmarks = [NSSet set];
        _staleBookmarks = [NSSet set];
        _inaccessiblePaths = [NSSet set];
        _bookmarked = [NSMutableArray array];
        _started = [NSMutableArray array];
        _stopped = [NSMutableArray array];
        _clonedSources = [NSMutableArray array];
        _clonedDestinations = [NSMutableArray array];
        _createdDirectories = [NSMutableArray array];
        _writtenFiles = [NSMutableDictionary dictionary];
        _removedPaths = [NSMutableArray array];
    }
    return self;
}

- (NSArray<FileSystemFakeEntry *> *)entries
{
    return [_entries copy];
}

- (void)setEntries:(NSArray<FileSystemFakeEntry *> *)entries
{
    _entries = [entries mutableCopy];
}

- (NSArray<NSString *> *)bookmarked
{
    return [_bookmarked copy];
}

- (NSArray<NSString *> *)started
{
    return [_started copy];
}

- (NSArray<NSString *> *)stopped
{
    return [_stopped copy];
}

- (NSArray<NSString *> *)clonedSources
{
    return [_clonedSources copy];
}

- (NSArray<NSString *> *)clonedDestinations
{
    return [_clonedDestinations copy];
}

- (NSArray<NSString *> *)createdDirectories
{
    return [_createdDirectories copy];
}

- (NSDictionary<NSString *, NSData *> *)writtenFiles
{
    return [_writtenFiles copy];
}

- (NSArray<NSString *> *)removedPaths
{
    return [_removedPaths copy];
}

- (void)addPath:(NSString *)path
{
    [self addPath:path kind:FileSystemFakeKindFile localizedName:nil];
}

- (void)addPath:(NSString *)path kind:(FileSystemFakeKind)kind
{
    [self addPath:path kind:kind localizedName:nil];
}

- (void)addPath:(NSString *)path
             kind:(FileSystemFakeKind)kind
    localizedName:(nullable NSString *)localizedName
{
    [_entries
        addObject:[[FileSystemFakeEntry alloc] initWithPath:path
                                                       kind:kind
                                              localizedName:localizedName]];
}

- (void)addPath:(NSString *)path size:(unsigned long long)size;
{
    [_entries addObject:[[FileSystemFakeEntry alloc]
                             initWithPath:path
                                     kind:FileSystemFakeKindFile
                            localizedName:nil
                                     size:size]];
}

- (void)addPath:(NSString *)path
           size:(unsigned long long)size
          mtime:(time_t)mtime;
{
    [_entries addObject:[[FileSystemFakeEntry alloc]
                             initWithPath:path
                                     kind:FileSystemFakeKindFile
                            localizedName:nil
                                     size:size
                                    mtime:mtime
                                 contents:nil]];
}

- (void)addPath:(NSString *)path contents:(NSData *)contents;
{
    [_entries addObject:[[FileSystemFakeEntry alloc]
                             initWithPath:path
                                     kind:FileSystemFakeKindFile
                            localizedName:nil
                                     size:contents.length
                                    mtime:0
                                 contents:contents]];
}

+ (NSData *)bookmarkForPath:(NSString *)path
{
    return [path dataUsingEncoding:NSUTF8StringEncoding];
}

- (nullable NSURL *)getMusicDirectoryURLAndReturnError:(NSError **)error
{
    if (!_musicDirectoryURL) {
        fail(@"getMusicDirectoryURL", error);
    }
    return _musicDirectoryURL;
}

- (nullable NSURL *)getApplicationSupportDirectoryURLAndReturnError:
    (NSError **)error
{
    if (!_applicationSupportDirectoryURL) {
        fail(@"getApplicationSupportDirectoryURL", error);
    }
    return _applicationSupportDirectoryURL;
}

- (BOOL)createDirectoryAt:(NSURL *)url error:(NSError **)error
{
    if ([_uncreatableDirectories containsObject:url.path]) {
        fail(url.path, error);
        return NO;
    }
    [_createdDirectories addObject:url.path];
    return YES;
}

- (BOOL)excludeFromBackup:(NSURL *)url error:(NSError **)error
{
    fail(url.path, error);
    return NO;
}

// Entries come back in insertion order so tests can see the loader sort.
- (nullable NSArray<NSURL *> *)listDirectory:(NSURL *)directory
                                       error:(NSError **)error
{
    if ([_unlistableDirectories containsObject:directory.path]) {
        fail(directory.path, error);
        return nil;
    }
    NSMutableArray<NSURL *> *urls = [NSMutableArray array];
    for (FileSystemFakeEntry *entry in _entries) {
        if (![entry.path.stringByDeletingLastPathComponent
                isEqualToString:directory.path])
        {
            continue;
        }
        BOOL isDirectory = entry.kind == FileSystemFakeKindDirectory
            || entry.kind == FileSystemFakeKindPackage;
        [urls addObject:[NSURL fileURLWithPath:entry.path
                                   isDirectory:isDirectory]];
    }
    return urls;
}

- (nullable FileSystemItemInfo *)getFileInfo:(NSURL *)url
                                       error:(NSError **)error
{
    FileSystemFakeEntry *entry = [self entryForPath:url.path];
    if ([_unreadableEntries containsObject:url.path] || !entry) {
        fail(url.path, error);
        return nil;
    }
    return [[FileSystemItemInfo alloc]
        initWithIsDirectory:entry.kind == FileSystemFakeKindDirectory
        || entry.kind == FileSystemFakeKindPackage
              isRegularFile:entry.kind == FileSystemFakeKindFile
                  isPackage:entry.kind == FileSystemFakeKindPackage
              localizedName:entry.localizedName];
}

- (BOOL)getSize:(unsigned long long *)size
          mtime:(time_t *)mtime
         ofFile:(NSURL *)url
          error:(NSError **)error;
{
    FileSystemFakeEntry *entry = [self entryForPath:url.path];
    if ([_unsizeableFiles containsObject:url.path] || !entry) {
        fail(url.path, error);
        return NO;
    }
    *size = entry.size;
    *mtime = entry.mtime;
    return YES;
}

// Contents arrive a few bytes at a time so tests see callers handle a file
// that spans several chunks.
- (BOOL)readFile:(NSURL *)url
          chunks:(void(NS_NOESCAPE ^)(const void *bytes, size_t length))chunk
           error:(NSError **)error;
{
    static const NSUInteger chunkLength = 4;
    FileSystemFakeEntry *entry = [self entryForPath:url.path];
    if ([_unreadableFiles containsObject:url.path] || !entry) {
        fail(url.path, error);
        return NO;
    }
    NSData *contents = entry.contents ?: [NSData data];
    const uint8_t *bytes = contents.bytes;
    for (NSUInteger offset = 0; offset < contents.length; offset += chunkLength)
    {
        chunk(bytes + offset, MIN(chunkLength, contents.length - offset));
    }
    return YES;
}

- (nullable id<FileReader>)openFileForReading:(NSURL *)url
                                        error:(NSError **)error;
{
    FileSystemFakeEntry *entry = [self entryForPath:url.path];
    if ([_unreadableFiles containsObject:url.path] || !entry) {
        fail(url.path, error);
        return nil;
    }
    NSError *readError = [_unreadableAfterOpenFiles containsObject:url.path]
        ? operationFailed(url.path)
        : nil;
    return
        [[FileReaderFake alloc] initWithContents:entry.contents ?: [NSData data]
                                           error:readError];
}

- (nullable FileSystemFakeEntry *)entryForPath:(NSString *)path
{
    for (FileSystemFakeEntry *entry in _entries) {
        if ([entry.path isEqualToString:path]) {
            return entry;
        }
    }
    return nil;
}

- (nullable id<FileWriter>)openFileForWriting:(NSURL *)url
                                        error:(NSError **)error;
{
    if ([_unwritableFiles containsObject:url.path]) {
        fail(url.path, error);
        return nil;
    }
    NSError *writeError = [_unwritableAfterOpenFiles containsObject:url.path]
        ? operationFailed(url.path)
        : nil;
    return [[FileWriterFake alloc] initWithPath:url.path
                                   writtenFiles:_writtenFiles
                                          error:writeError];
}

- (BOOL)writeData:(NSData *)data toFile:(NSURL *)url error:(NSError **)error;
{
    if (_writeDataToFileError) {
        if (error) *error = _writeDataToFileError;
        return NO;
    }
    _writtenFiles[url.path] = [data copy];
    return YES;
}

- (BOOL)removeItemAtURL:(NSURL *)URL error:(NSError **)error;
{
    if (_removeItemAtURLError) {
        if (error) *error = _removeItemAtURLError;
        return NO;
    }
    [_removedPaths addObject:URL.path];
    return YES;
}

- (BOOL)cloneFile:(NSURL *)source
           toFile:(NSURL *)destination
            error:(NSError **)error;
{
    if (_cloneFileToFileError) {
        if (error) *error = _cloneFileToFileError;
        return NO;
    }
    [_clonedSources addObject:source.path];
    [_clonedDestinations addObject:destination.path];
    return YES;
}

#if TARGET_OS_OSX
- (nullable NSData *)makeSecurityScopedBookmarkFor:(NSURL *)url
                                             error:(NSError **)error
{
    if ([_unbookmarkablePaths containsObject:url.path]) {
        fail(url.path, error);
        return nil;
    }
    [_bookmarked addObject:url.path];
    return [FileSystemFake bookmarkForPath:url.path];
}

- (nullable ResolvedBookmark *)resolveSecurityScopedBookmark:(NSData *)bookmark
                                                       error:(NSError **)error
{
    NSString *path = [[NSString alloc] initWithData:bookmark
                                           encoding:NSUTF8StringEncoding]
        ?: @"";
    if ([_unresolvableBookmarks containsObject:path]) {
        fail(path, error);
        return nil;
    }
    return [[ResolvedBookmark alloc]
        initWithURL:[NSURL fileURLWithPath:path isDirectory:YES]
            isStale:[_staleBookmarks containsObject:path]];
}

- (BOOL)startAccessing:(NSURL *)url
{
    if ([_inaccessiblePaths containsObject:url.path]) {
        return NO;
    }
    [_started addObject:url.path];
    return YES;
}

- (void)stopAccessing:(NSURL *)url
{
    [_stopped addObject:url.path];
}
#endif

@end
