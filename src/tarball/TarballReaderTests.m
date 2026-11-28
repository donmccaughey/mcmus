#import <XCTest/XCTest.h>

#import "FileSystemFake.h"
#import "FileSystemFakeErrorMatching.h"
#import "TarballEntry.h"
#import "TarballReader.h"
#import "TarballWriter.h"
#import "archive.h"
#import "archive_entry.h"


@interface TarballReaderTests : XCTestCase
@end


static NSString *const sourceDirectoryPath = @"/snapshot";
static NSString *const musicDirectoryPath = @"/Music";
static NSString *const tarballPath = @"/Downloads/tracks.tar";


static NSData *utf8(NSString *string)
{
    return [string dataUsingEncoding:NSUTF8StringEncoding];
}


static NSData *patterned_data(NSUInteger length)
{
    NSMutableData *data = [NSMutableData dataWithLength:length];
    uint8_t *bytes = data.mutableBytes;
    for (NSUInteger i = 0; i < length; ++i) {
        bytes[i] = (uint8_t)(i * 31 % 251);
    }
    return data;
}


static NSString *music_path(NSString *relativePath)
{
    return [musicDirectoryPath stringByAppendingPathComponent:relativePath];
}


// Goes around `TarballWriter` to make entries it would never write.
static NSData *tar_with_entry(NSString *path, mode_t fileType, NSData *contents)
{
    NSMutableData *buffer = [NSMutableData dataWithLength:64 * 1024];
    size_t used = 0;
    struct archive *tar = archive_write_new();
    XCTAssertEqual(archive_write_set_format_gnutar(tar), ARCHIVE_OK);
    XCTAssertEqual(
        archive_write_open_memory(
            tar, buffer.mutableBytes, buffer.length, &used
        ),
        ARCHIVE_OK
    );
    struct archive_entry *entry = archive_entry_new();
    archive_entry_copy_pathname(entry, path.UTF8String);
    archive_entry_set_filetype(entry, fileType);
    archive_entry_set_perm(entry, 0644);
    archive_entry_set_size(entry, (la_int64_t)contents.length);
    if (AE_IFLNK == fileType) archive_entry_set_symlink(entry, "/etc/hosts");
    XCTAssertEqual(
        archive_write_header(tar, entry),
        ARCHIVE_OK,
        @"%s",
        archive_error_string(tar)
    );
    archive_write_data(tar, contents.bytes, contents.length);
    archive_entry_free(entry);
    XCTAssertEqual(archive_write_close(tar), ARCHIVE_OK);
    XCTAssertEqual(archive_write_free(tar), ARCHIVE_OK);
    buffer.length = used;
    return buffer;
}


@implementation TarballReaderTests {
    FileSystemFake *_sourceFileSystem;
    NSMutableArray<TarballEntry *> *_entries;
    FileSystemFake *_fileSystem;
}


- (void)setUp;
{
    [super setUp];
    self.continueAfterFailure = NO;
    _sourceFileSystem = [FileSystemFake new];
    _entries = [NSMutableArray array];
    _fileSystem = [FileSystemFake new];
}


// The source path comes from a URL as the writer's does, because a file URL
// decomposes the non-ASCII characters of its path.
- (void)addFile:(NSString *)relativePath contents:(NSData *)contents;
{
    NSURL *sourceDirectory = [NSURL fileURLWithPath:sourceDirectoryPath
                                        isDirectory:YES];
    NSURL *file = [sourceDirectory URLByAppendingPathComponent:relativePath
                                                   isDirectory:NO];
    [_sourceFileSystem addPath:file.path contents:contents];
    [_entries
        addObject:[[TarballEntry alloc] initWithRelativePath:relativePath
                                                        size:contents.length
                                                       mtime:0]];
}


- (NSData *)tarOfAddedFiles;
{
    TarballWriter *writer = [[TarballWriter alloc]
        initWithBaseDirectory:[NSURL fileURLWithPath:sourceDirectoryPath
                                         isDirectory:YES]
                      entries:_entries
                   fileSystem:_sourceFileSystem];
    NSMutableData *tar = [NSMutableData data];
    while (tar.length < writer.tarballSize) {
        NSError *error;
        NSData *buffer = [writer nextBufferAndReturnError:&error];
        XCTAssertNotNil(buffer, @"%@", error);
        [tar appendData:buffer];
    }
    return tar;
}


- (TarballReader *)readerOfTar:(NSData *)tar;
{
    [_fileSystem addPath:tarballPath contents:tar];
    return [[TarballReader alloc]
        initWithTarball:[NSURL fileURLWithPath:tarballPath]
          baseDirectory:[NSURL fileURLWithPath:musicDirectoryPath
                                   isDirectory:YES]
             fileSystem:_fileSystem];
}


- (TarballReader *)readerOfAddedFiles;
{
    return [self readerOfTar:[self tarOfAddedFiles]];
}


- (NSError *)failureFrom:(TarballReader *)reader;
{
    NSError *error;
    XCTAssertFalse([reader extractAndReturnError:&error]);
    XCTAssertNotNil(error);
    return error;
}


- (void)assertUnsafeEntryIsRejected:(NSData *)tar;
{
    TarballReader *reader = [self readerOfTar:tar];

    NSError *error = [self failureFrom:reader];

    XCTAssertEqualObjects(error.domain, TarballErrorDomain);
    XCTAssertEqual(error.code, TarballErrorCodeUnsafeEntry);
    XCTAssertEqualObjects(reader.extractedPaths, @[]);
    XCTAssertEqualObjects(_fileSystem.writtenFiles, @{});
}


#pragma mark - extracted files


- (void)testFilesAreWrittenUnderTheBaseDirectory;
{
    [self addFile:@"Artist/Album/First.mp3" contents:utf8(@"first")];
    [self addFile:@"Artist/Album/Second.m4a" contents:utf8(@"second track")];
    [self addFile:@"Loose.mp3" contents:utf8(@"loose")];
    TarballReader *reader = [self readerOfAddedFiles];

    NSError *error;
    BOOL extracted = [reader extractAndReturnError:&error];

    XCTAssertTrue(extracted, @"%@", error);
    NSDictionary<NSString *, NSData *> *expected = @{
        @"/Music/Artist/Album/First.mp3": utf8(@"first"),
        @"/Music/Artist/Album/Second.m4a": utf8(@"second track"),
        @"/Music/Loose.mp3": utf8(@"loose"),
    };
    XCTAssertEqualObjects(_fileSystem.writtenFiles, expected);
}


- (void)testExtractedPathsAreInTarOrder;
{
    [self addFile:@"B/Second.mp3" contents:utf8(@"2")];
    [self addFile:@"A/First.mp3" contents:utf8(@"1")];
    TarballReader *reader = [self readerOfAddedFiles];

    XCTAssertTrue([reader extractAndReturnError:NULL]);

    NSArray<NSString *> *expected = @[@"B/Second.mp3", @"A/First.mp3"];
    XCTAssertEqualObjects(reader.extractedPaths, expected);
}


- (void)testParentDirectoryIsCreatedForEachFile;
{
    [self addFile:@"Artist/Album/Track.mp3" contents:utf8(@"track")];
    [self addFile:@"Loose.mp3" contents:utf8(@"loose")];
    TarballReader *reader = [self readerOfAddedFiles];

    XCTAssertTrue([reader extractAndReturnError:NULL]);

    NSArray<NSString *> *expected = @[@"/Music/Artist/Album", @"/Music"];
    XCTAssertEqualObjects(_fileSystem.createdDirectories, expected);
}


- (void)testEmptyFileIsWritten;
{
    [self addFile:@"Empty.mp3" contents:[NSData data]];
    TarballReader *reader = [self readerOfAddedFiles];

    XCTAssertTrue([reader extractAndReturnError:NULL]);

    XCTAssertEqualObjects(
        _fileSystem.writtenFiles[@"/Music/Empty.mp3"], [NSData data]
    );
}


- (void)testFileLargerThanTheBuffersIsWrittenWhole;
{
    NSData *contents = patterned_data(3 * 1024 * 1024 + 17);
    [self addFile:@"Long.mp3" contents:contents];
    [self addFile:@"After.mp3" contents:utf8(@"after")];
    TarballReader *reader = [self readerOfAddedFiles];

    XCTAssertTrue([reader extractAndReturnError:NULL]);

    XCTAssertEqualObjects(
        _fileSystem.writtenFiles[@"/Music/Long.mp3"], contents
    );
    XCTAssertEqualObjects(
        _fileSystem.writtenFiles[@"/Music/After.mp3"], utf8(@"after")
    );
}


- (void)testPathLongerThanTheTarNameFieldIsKept;
{
    NSString *album = [@"" stringByPaddingToLength:120
                                        withString:@"Album "
                                   startingAtIndex:0];
    NSString *path = [NSString stringWithFormat:@"Artist/%@/Track.mp3", album];
    [self addFile:path contents:utf8(@"track")];
    TarballReader *reader = [self readerOfAddedFiles];

    XCTAssertTrue([reader extractAndReturnError:NULL]);

    XCTAssertEqualObjects(reader.extractedPaths, @[path]);
    XCTAssertNotNil(_fileSystem.writtenFiles[music_path(path)]);
}


- (void)testNonASCIIPathIsKeptByteForByte;
{
    NSString *composed = @"Björk/Debut/Venus as a Boy.mp3";
    NSString *decomposed = @"Björk/Debut/Human Behaviour.mp3";
    [self addFile:composed contents:utf8(@"venus")];
    [self addFile:decomposed contents:utf8(@"human")];
    TarballReader *reader = [self readerOfAddedFiles];

    XCTAssertTrue([reader extractAndReturnError:NULL]);

    NSArray<NSData *> *extracted =
        @[utf8(reader.extractedPaths[0]), utf8(reader.extractedPaths[1])];
    NSArray<NSData *> *expected = @[utf8(composed), utf8(decomposed)];
    XCTAssertEqualObjects(extracted, expected);
}


- (void)testTarWithNoEntriesExtractsNothing;
{
    TarballReader *reader = [self readerOfAddedFiles];

    NSError *error;
    BOOL extracted = [reader extractAndReturnError:&error];

    XCTAssertTrue(extracted, @"%@", error);
    XCTAssertEqualObjects(reader.extractedPaths, @[]);
    XCTAssertEqualObjects(_fileSystem.writtenFiles, @{});
}


#pragma mark - unsafe entries


- (void)testEntryClimbingOutOfTheBaseDirectoryIsRejected;
{
    [self
        assertUnsafeEntryIsRejected:tar_with_entry(
                                        @"../Outside.mp3", AE_IFREG, utf8(@"x")
                                    )];
}


- (void)testEntryClimbingOutFromASubdirectoryIsRejected;
{
    [self assertUnsafeEntryIsRejected:tar_with_entry(
                                          @"Artist/../../Outside.mp3",
                                          AE_IFREG,
                                          utf8(@"x")
                                      )];
}


- (void)testEntryWithAbsolutePathIsRejected;
{
    [self assertUnsafeEntryIsRejected:tar_with_entry(
                                          @"/tmp/Outside.mp3",
                                          AE_IFREG,
                                          utf8(@"x")
                                      )];
}


- (void)testDirectoryEntryIsRejected;
{
    [self assertUnsafeEntryIsRejected:tar_with_entry(
                                          @"Artist/", AE_IFDIR, [NSData data]
                                      )];
}


- (void)testSymbolicLinkEntryIsRejected;
{
    [self assertUnsafeEntryIsRejected:tar_with_entry(
                                          @"Link.mp3", AE_IFLNK, [NSData data]
                                      )];
}


- (void)testFileNameContainingTwoDotsIsExtracted;
{
    NSData *tar = tar_with_entry(@"Artist/Wait...mp3", AE_IFREG, utf8(@"x"));
    TarballReader *reader = [self readerOfTar:tar];

    XCTAssertTrue([reader extractAndReturnError:NULL]);

    XCTAssertEqualObjects(reader.extractedPaths, @[@"Artist/Wait...mp3"]);
}


#pragma mark - failures


- (void)testMissingTarballFails;
{
    TarballReader *reader = [[TarballReader alloc]
        initWithTarball:[NSURL fileURLWithPath:tarballPath]
          baseDirectory:[NSURL fileURLWithPath:musicDirectoryPath
                                   isDirectory:YES]
             fileSystem:_fileSystem];

    NSError *error = [self failureFrom:reader];

    XCTAssertEqualObjects(fileSystemFakeErrorPath(error), tarballPath);
}


- (void)testFailureReadingTheTarballIsReported;
{
    [self addFile:@"Track.mp3" contents:utf8(@"track")];
    TarballReader *reader = [self readerOfAddedFiles];
    _fileSystem.unreadableAfterOpenFiles = [NSSet setWithObject:tarballPath];

    NSError *error = [self failureFrom:reader];

    XCTAssertEqualObjects(fileSystemFakeErrorPath(error), tarballPath);
    XCTAssertEqualObjects(reader.extractedPaths, @[]);
}


- (void)testEmptyTarballFails;
{
    TarballReader *reader = [self readerOfTar:[NSData data]];

    NSError *error = [self failureFrom:reader];

    XCTAssertEqualObjects(error.domain, TarballErrorDomain);
    XCTAssertEqual(error.code, TarballErrorCodeArchiveFailed);
}


- (void)testTarballThatIsNotATarFileFails;
{
    NSMutableData *garbage = [NSMutableData dataWithLength:2048];
    memset(garbage.mutableBytes, 0xff, garbage.length);
    TarballReader *reader = [self readerOfTar:garbage];

    NSError *error = [self failureFrom:reader];

    XCTAssertEqualObjects(error.domain, TarballErrorDomain);
    XCTAssertEqual(error.code, TarballErrorCodeArchiveFailed);
    XCTAssertEqualObjects(_fileSystem.writtenFiles, @{});
}


- (void)testTruncatedTarballKeepsTheFilesBeforeTheTruncation;
{
    [self addFile:@"Whole.mp3" contents:utf8(@"whole")];
    [self addFile:@"Cut.mp3" contents:patterned_data(3000)];
    NSData *tar = [self tarOfAddedFiles];
    NSUInteger secondEntryData = 512 + 512 + 512;
    NSData *truncated =
        [tar subdataWithRange:NSMakeRange(0, secondEntryData + 1000)];
    TarballReader *reader = [self readerOfTar:truncated];

    NSError *error = [self failureFrom:reader];

    XCTAssertEqualObjects(error.domain, TarballErrorDomain);
    XCTAssertEqual(error.code, TarballErrorCodeArchiveFailed);
    XCTAssertEqualObjects(reader.extractedPaths, @[@"Whole.mp3"]);
    XCTAssertEqualObjects(_fileSystem.removedPaths, @[@"/Music/Cut.mp3"]);
}


- (void)testDirectoryThatCannotBeCreatedFails;
{
    [self addFile:@"Artist/Track.mp3" contents:utf8(@"track")];
    TarballReader *reader = [self readerOfAddedFiles];
    _fileSystem.uncreatableDirectories = [NSSet setWithObject:@"/Music/Artist"];

    NSError *error = [self failureFrom:reader];

    XCTAssertEqualObjects(fileSystemFakeErrorPath(error), @"/Music/Artist");
    XCTAssertEqualObjects(reader.extractedPaths, @[]);
    XCTAssertEqualObjects(_fileSystem.writtenFiles, @{});
}


- (void)testFileThatCannotBeOpenedStopsTheExtraction;
{
    [self addFile:@"First.mp3" contents:utf8(@"first")];
    [self addFile:@"Second.mp3" contents:utf8(@"second")];
    [self addFile:@"Third.mp3" contents:utf8(@"third")];
    TarballReader *reader = [self readerOfAddedFiles];
    _fileSystem.unwritableFiles = [NSSet setWithObject:@"/Music/Second.mp3"];

    NSError *error = [self failureFrom:reader];

    XCTAssertEqualObjects(fileSystemFakeErrorPath(error), @"/Music/Second.mp3");
    XCTAssertEqualObjects(reader.extractedPaths, @[@"First.mp3"]);
    XCTAssertEqualObjects(
        _fileSystem.writtenFiles.allKeys, @[@"/Music/First.mp3"]
    );
}


- (void)testFailedWriteRemovesThePartFileAndStopsTheExtraction;
{
    [self addFile:@"First.mp3" contents:utf8(@"first")];
    [self addFile:@"Second.mp3" contents:utf8(@"second")];
    [self addFile:@"Third.mp3" contents:utf8(@"third")];
    TarballReader *reader = [self readerOfAddedFiles];
    _fileSystem.unwritableAfterOpenFiles =
        [NSSet setWithObject:@"/Music/Second.mp3"];

    NSError *error = [self failureFrom:reader];

    XCTAssertEqualObjects(fileSystemFakeErrorPath(error), @"/Music/Second.mp3");
    XCTAssertEqualObjects(reader.extractedPaths, @[@"First.mp3"]);
    XCTAssertEqualObjects(_fileSystem.removedPaths, @[@"/Music/Second.mp3"]);
    XCTAssertNil(_fileSystem.writtenFiles[@"/Music/Third.mp3"]);
}


- (void)testExtractingAgainStartsOver;
{
    [self addFile:@"Track.mp3" contents:utf8(@"track")];
    TarballReader *reader = [self readerOfAddedFiles];
    XCTAssertTrue([reader extractAndReturnError:NULL]);

    XCTAssertTrue([reader extractAndReturnError:NULL]);

    XCTAssertEqualObjects(reader.extractedPaths, @[@"Track.mp3"]);
}


@end
