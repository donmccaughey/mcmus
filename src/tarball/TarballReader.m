#import "TarballReader.h"

#import "FileSystem.h"
#import "archive.h"
#import "archive_entry.h"


static const NSUInteger bufferLength = 1024 * 1024;


static NSError *archive_error(struct archive *_Nullable archive)
{
    const char *message = archive ? archive_error_string(archive) : NULL;
    return tarballError(
        TarballErrorCodeArchiveFailed,
        message ? @(message) : @"The tar archive could not be read."
    );
}


static NSString *_Nullable entry_path(struct archive_entry *entry)
{
    const char *pathname = archive_entry_pathname(entry);
    return pathname ? [NSString stringWithUTF8String:pathname] : nil;
}


static NSError *unsafe_entry_error(struct archive_entry *entry)
{
    return tarballError(
        TarballErrorCodeUnsafeEntry,
        [NSString stringWithFormat:@"The tar entry '%@' is not a file inside "
                                   @"the destination directory.",
                                   entry_path(entry) ?: @"(not UTF-8)"]
    );
}


// The tar file comes from another device, so an entry must not be able to
// name a file outside the directory it is extracted into.
static NSString *_Nullable safe_relative_path(struct archive_entry *entry)
{
    if (AE_IFREG != archive_entry_filetype(entry)) return nil;
    NSString *path = entry_path(entry);
    if (!path.length || [path hasPrefix:@"/"] || [path hasSuffix:@"/"]) {
        return nil;
    }
    NSArray<NSString *> *components = [path componentsSeparatedByString:@"/"];
    return [components containsObject:@".."] ? nil : path;
}


@interface TarballReader ()

- (la_ssize_t)readTarballInto:(const void **)buffer;

@end


static la_ssize_t read_tarball(
    struct archive *archive, void *client_data, const void **buffer
)
{
    return [(__bridge TarballReader *)client_data readTarballInto:buffer];
}


@implementation TarballReader {
    NSMutableArray<NSString *> *_extractedPaths;
    NSMutableData *_tarballBuffer;
    NSMutableData *_fileBuffer;
    id<FileReader> _Nullable _reader;
    NSError *_Nullable _readFailure;
}


- (instancetype)initWithTarball:(NSURL *)tarball
                  baseDirectory:(NSURL *)baseDirectory
                     fileSystem:(id<FileSystem>)fileSystem;
{
    self = [super init];
    if (!self) return nil;

    _tarball = tarball;
    _baseDirectory = baseDirectory;
    _fileSystem = fileSystem;
    _extractedPaths = [NSMutableArray array];

    return self;
}


- (NSArray<NSString *> *)extractedPaths;
{
    return [_extractedPaths copy];
}


- (BOOL)extractAndReturnError:(NSError **)error;
{
    [_extractedPaths removeAllObjects];
    _readFailure = nil;

    NSError *failure;
    _reader = [_fileSystem openFileForReading:_tarball error:&failure];
    if (_reader) {
        _tarballBuffer = [NSMutableData dataWithLength:bufferLength];
        _fileBuffer = [NSMutableData dataWithLength:bufferLength];
        failure = [self extractArchive];
        [_reader close];
        _reader = nil;
        _tarballBuffer = nil;
        _fileBuffer = nil;
    }

    if (failure && error) *error = failure;
    return !failure;
}


- (la_ssize_t)readTarballInto:(const void **)buffer;
{
    NSError *error;
    NSInteger count = [_reader readInto:_tarballBuffer.mutableBytes
                                 length:_tarballBuffer.length
                                  error:&error];
    if (count < 0) _readFailure = error;
    *buffer = _tarballBuffer.bytes;
    return count;
}


// libarchive only knows that the read callback failed, so the error from the
// file system is the one worth reporting.
- (NSError *)failureOfArchive:(struct archive *)archive;
{
    return _readFailure ?: archive_error(archive);
}


- (nullable NSError *)extractArchive;
{
    struct archive *archive = archive_read_new();
    if (!archive) return archive_error(NULL);

    NSError *failure = nil;
    if (ARCHIVE_OK == archive_read_support_format_tar(archive)
        && ARCHIVE_OK
            == archive_read_open(
                archive, (__bridge void *)self, NULL, read_tarball, NULL
            ))
    {
        failure = [self extractEntriesOfArchive:archive];
    } else {
        failure = [self failureOfArchive:archive];
    }
    archive_read_free(archive);
    return failure;
}


- (nullable NSError *)extractEntriesOfArchive:(struct archive *)archive;
{
    struct archive_entry *entry;
    int status;
    while (ARCHIVE_OK == (status = archive_read_next_header(archive, &entry))) {
        NSError *failure = [self extractEntry:entry ofArchive:archive];
        if (failure) return failure;
    }
    return ARCHIVE_EOF == status ? nil : [self failureOfArchive:archive];
}


- (nullable NSError *)extractEntry:(struct archive_entry *)entry
                         ofArchive:(struct archive *)archive;
{
    NSString *path = safe_relative_path(entry);
    if (!path) return unsafe_entry_error(entry);

    NSURL *file = [_baseDirectory URLByAppendingPathComponent:path
                                                  isDirectory:NO];
    NSError *error;
    BOOL hasDirectory =
        [_fileSystem createDirectoryAt:file.URLByDeletingLastPathComponent
                                 error:&error];
    if (!hasDirectory) return error;
    id<FileWriter> writer = [_fileSystem openFileForWriting:file error:&error];
    if (!writer) return error;

    NSError *failure = [self copyDataOfArchive:archive toWriter:writer];
    if (![writer closeAndReturnError:&error] && !failure) failure = error;
    if (failure) {
        [_fileSystem removeItemAtURL:file error:NULL];
        return failure;
    }

    [_extractedPaths addObject:path];
    return nil;
}


- (nullable NSError *)copyDataOfArchive:(struct archive *)archive
                               toWriter:(id<FileWriter>)writer;
{
    la_ssize_t count;
    while (0
           < (count = archive_read_data(
                  archive, _fileBuffer.mutableBytes, _fileBuffer.length
              )))
    {
        NSError *error;
        BOOL wrote = [writer writeBytes:_fileBuffer.bytes
                                 length:(size_t)count
                                  error:&error];
        if (!wrote) return error;
    }
    return count < 0 ? [self failureOfArchive:archive] : nil;
}


@end
