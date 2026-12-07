#import <TargetConditionals.h>
#if TARGET_OS_OSX


#import <Foundation/Foundation.h>
#import <os/log.h>

#import "FileSharingConnection.h"
#import "HTTPResponse.h"


@class HTTPRequest;


NS_ASSUME_NONNULL_BEGIN


os_log_t fileSharingServerLog(void);


// Logs the requests of one connection to the file sharing server, each with
// the time it took and, when it failed, the reason.
@interface FileSharingConnectionLog : NSObject

- (instancetype)initWithConnectionID:(NSUInteger)connectionID
    NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;

- (void)connectionDidOpenFrom:(NSString *)clientAddress;
- (void)requestDidBegin;
// The request is nil when it could not be parsed.
- (void)didReceiveRequest:(nullable HTTPRequest *)request;
// The text says why the request failed, and is nil when the status is OK.
- (void)willRespondWithStatus:(HTTPStatus)status text:(nullable NSString *)text;
- (void)willSendTarballOfSize:(unsigned long long)size
                    fileCount:(NSUInteger)fileCount;
- (void)requestDidEnd;
- (void)connectionDidCloseBecause:(FileSharingConnectionCloseReason)reason;

@end


NS_ASSUME_NONNULL_END


#endif
