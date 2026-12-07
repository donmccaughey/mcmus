#import <XCTest/XCTest.h>

#import "FileShare.h"
#import "FileShareList.h"


static FileShare *fileShare(
    uint32_t interfaceIndex, char const *serviceName, char const *domain
)
{
    return [[FileShare alloc] initWithInterfaceIndex:interfaceIndex
                                         serviceName:serviceName
                                             regtype:"_mcmus._tcp."
                                         replyDomain:domain];
}


@interface FileShareListTests : XCTestCase
@end


@implementation FileShareListTests


- (void)testKeepsNothingFromAnEmptyList;
{
    XCTAssertEqualObjects(FileSharesIgnoringInterface(@[]), @[]);
}


- (void)testKeepsTheFirstOfSharesDifferingOnlyByInterface;
{
    FileShare *onFirstInterface = fileShare(4, "Mac", "local.");
    FileShare *onSecondInterface = fileShare(7, "Mac", "local.");

    NSArray<FileShare *> *unique =
        FileSharesIgnoringInterface(@[onFirstInterface, onSecondInterface]);

    XCTAssertEqual(unique.count, 1UL);
    XCTAssertEqual(unique[0].interfaceIndex, 4UL);
}


- (void)testKeepsSharesWithDifferentNamesInOrder;
{
    FileShare *studio = fileShare(4, "Studio", "local.");
    FileShare *laptop = fileShare(4, "Laptop", "local.");
    FileShare *studioAgain = fileShare(7, "Studio", "local.");

    NSArray<FileShare *> *unique =
        FileSharesIgnoringInterface(@[studio, laptop, studioAgain]);

    XCTAssertEqualObjects(unique, (@[studio, laptop]));
}


- (void)testKeepsSharesWithTheSameNameInDifferentDomains;
{
    FileShare *local = fileShare(4, "Mac", "local.");
    FileShare *remote = fileShare(4, "Mac", "example.com.");

    NSArray<FileShare *> *unique =
        FileSharesIgnoringInterface(@[local, remote]);

    XCTAssertEqualObjects(unique, (@[local, remote]));
}


@end
