#import "FileSharingConnectionLog.h"

#if TARGET_OS_OSX


#import "HTTPRequestParser.h"


os_log_t fileSharingServerLog(void)
{
    static os_log_t log;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ log = os_log_create("cc.donm.mcmus", "server"); });
    return log;
}


static double milliseconds_since(uint64_t start)
{
    uint64_t elapsed = clock_gettime_nsec_np(CLOCK_MONOTONIC) - start;
    return elapsed / 1e6;
}


static NSString *request_description(HTTPRequest *_Nullable request)
{
    if (!request) return @"invalid request";
    return [NSString stringWithFormat:@"%@ %@", request.method, request.path];
}


static NSString *timeout_description(BOOL hasRequest, BOOL isRequestReceived)
{
    if (!hasRequest) return @"timed out while idle";
    if (!isRequestReceived) return @"timed out reading the request";
    return @"timed out sending the response";
}


@implementation FileSharingConnectionLog {
    NSUInteger _connectionID;
    BOOL _hasRequest;
    BOOL _isRequestReceived;
    uint64_t _requestStart;
    NSString *_requestDescription;
    HTTPStatus _status;
    NSString *_Nullable _failureText;
}


- (instancetype)initWithConnectionID:(NSUInteger)connectionID;
{
    self = [super init];
    if (!self) return nil;

    _connectionID = connectionID;

    return self;
}


- (void)connectionDidOpenFrom:(NSString *)clientAddress;
{
    os_log(
        fileSharingServerLog(),
        "Connection %lu opened from %{public}@",
        _connectionID,
        clientAddress
    );
}


- (void)requestDidBegin;
{
    _hasRequest = YES;
    _isRequestReceived = NO;
    _requestStart = clock_gettime_nsec_np(CLOCK_MONOTONIC);
    _requestDescription = @"incomplete request";
    _status = 0;
    _failureText = nil;
    os_log(
        fileSharingServerLog(), "Connection %lu: request began", _connectionID
    );
}


- (void)didReceiveRequest:(nullable HTTPRequest *)request;
{
    [self beginPipelinedRequest];
    _isRequestReceived = YES;
    _requestDescription = request_description(request);
    os_log(
        fileSharingServerLog(),
        "Connection %lu: received %{public}@ in %.1f ms",
        _connectionID,
        _requestDescription,
        milliseconds_since(_requestStart)
    );
}


// A connection that already holds the start of the client's next request
// when a response ends goes straight on to that request, without reporting
// the end of one or the beginning of the other.
- (void)beginPipelinedRequest;
{
    if (!_isRequestReceived) return;
    [self requestDidEnd];
    [self requestDidBegin];
}


- (void)willRespondWithStatus:(HTTPStatus)status text:(nullable NSString *)text;
{
    _status = status;
    _failureText = [text copy];
}


- (void)willSendTarballOfSize:(unsigned long long)size
                    fileCount:(NSUInteger)fileCount;
{
    os_log(
        fileSharingServerLog(),
        "Connection %lu: sending %lu files in a tarball of %llu bytes",
        _connectionID,
        fileCount,
        size
    );
}


- (void)requestDidEnd;
{
    if (!_hasRequest) return;
    _hasRequest = NO;

    if (HTTPStatusOK == _status) {
        os_log(
            fileSharingServerLog(),
            "Connection %lu: %{public}@ ended with status %ld after %.1f ms",
            _connectionID,
            _requestDescription,
            _status,
            milliseconds_since(_requestStart)
        );
    } else {
        os_log_error(
            fileSharingServerLog(),
            "Connection %lu: %{public}@ failed with status %ld after %.1f ms: "
            "%{public}@",
            _connectionID,
            _requestDescription,
            _status,
            milliseconds_since(_requestStart),
            _failureText
        );
    }
}


- (void)connectionDidCloseBecause:(FileSharingConnectionCloseReason)reason;
{
    NSString *description = [self descriptionOf:reason];
    if (FileSharingConnectionCloseReasonResponseCompleted == reason) {
        [self requestDidEnd];
    } else if (_hasRequest) {
        _hasRequest = NO;
        os_log_error(
            fileSharingServerLog(),
            "Connection %lu: %{public}@ failed after %.1f ms: %{public}@",
            _connectionID,
            _requestDescription,
            milliseconds_since(_requestStart),
            description
        );
    }
    os_log(
        fileSharingServerLog(),
        "Connection %lu closed: %{public}@",
        _connectionID,
        description
    );
}


- (NSString *)descriptionOf:(FileSharingConnectionCloseReason)reason;
{
    switch (reason) {
    case FileSharingConnectionCloseReasonNotClosed: return @"not closed";
    case FileSharingConnectionCloseReasonClosedByServer:
        return @"closed by the server";
    case FileSharingConnectionCloseReasonClosedByClient:
        return @"closed by the client or the connection failed";
    case FileSharingConnectionCloseReasonTimedOut:
        return timeout_description(_hasRequest, _isRequestReceived);
    case FileSharingConnectionCloseReasonResponseCompleted:
        return @"the response was the last on the connection";
    case FileSharingConnectionCloseReasonResponseBodyFailed:
        return @"the response body could not be produced";
    case FileSharingConnectionCloseReasonReceivedTooMuchWhileResponding:
        return @"the client sent too much data during the response";
    }
}


@end


#endif
