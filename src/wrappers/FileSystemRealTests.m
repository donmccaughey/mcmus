#import <XCTest/XCTest.h>

#import "FileSystemReal.h"


@interface FileSystemRealTests : XCTestCase
@end


@implementation FileSystemRealTests {
    FileSystemReal *_fileSystem;
    NSURL *_directory;
}


- (void)setUp;
{
    [super setUp];
    self.continueAfterFailure = NO;
    _fileSystem = [FileSystemReal new];
    _directory = [NSFileManager.defaultManager.temporaryDirectory
        URLByAppendingPathComponent:NSUUID.UUID.UUIDString
                        isDirectory:YES];
    XCTAssertTrue([_fileSystem createDirectoryAt:_directory error:NULL]);
}


- (void)tearDown;
{
    [_fileSystem removeItemAtURL:_directory error:NULL];
    [super tearDown];
}


- (NSURL *)file:(NSString *)name;
{
    return [_directory URLByAppendingPathComponent:name isDirectory:NO];
}


- (void)testWriterCreatesFileFromSuccessiveWrites;
{
    NSURL *file = [self file:@"track.mp3"];
    NSError *error;
    id<FileWriter> writer = [_fileSystem openFileForWriting:file error:&error];
    XCTAssertNotNil(writer, @"%@", error);

    XCTAssertTrue([writer writeBytes:"first " length:6 error:&error]);
    XCTAssertTrue([writer writeBytes:"second" length:6 error:&error]);
    XCTAssertTrue([writer closeAndReturnError:&error], @"%@", error);

    XCTAssertEqualObjects(
        [NSData dataWithContentsOfURL:file],
        [@"first second" dataUsingEncoding:NSUTF8StringEncoding]
    );
}


- (void)testWriterEmptiesAnExistingFile;
{
    NSURL *file = [self file:@"track.mp3"];
    NSData *longer = [@"a longer file" dataUsingEncoding:NSUTF8StringEncoding];
    XCTAssertTrue([_fileSystem writeData:longer toFile:file error:NULL]);
    id<FileWriter> writer = [_fileSystem openFileForWriting:file error:NULL];

    XCTAssertTrue([writer writeBytes:"short" length:5 error:NULL]);
    XCTAssertTrue([writer closeAndReturnError:NULL]);

    XCTAssertEqualObjects(
        [NSData dataWithContentsOfURL:file],
        [@"short" dataUsingEncoding:NSUTF8StringEncoding]
    );
}


- (void)testOpeningForWritingFailsWhenTheDirectoryIsMissing;
{
    NSURL *file = [self file:@"missing/track.mp3"];

    NSError *error;
    id<FileWriter> writer = [_fileSystem openFileForWriting:file error:&error];

    XCTAssertNil(writer);
    XCTAssertEqualObjects(error.domain, NSPOSIXErrorDomain);
    XCTAssertEqual(error.code, ENOENT);
}


- (void)testWritingAfterCloseFails;
{
    id<FileWriter> writer =
        [_fileSystem openFileForWriting:[self file:@"track.mp3"] error:NULL];
    XCTAssertTrue([writer closeAndReturnError:NULL]);

    NSError *error;
    BOOL wrote = [writer writeBytes:"late" length:4 error:&error];

    XCTAssertFalse(wrote);
    XCTAssertEqualObjects(error.domain, NSPOSIXErrorDomain);
    XCTAssertEqual(error.code, EBADF);
}


@end
