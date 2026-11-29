#import "HTTPResponse.h"

#if TARGET_OS_OSX


#import <CFNetwork/CFNetwork.h>


static NSString *status_description(HTTPStatus status)
{
    switch (status) {
    case HTTPStatusOK: return @"OK";
    case HTTPStatusBadRequest: return @"Bad Request";
    case HTTPStatusNotFound: return @"Not Found";
    case HTTPStatusMethodNotAllowed: return @"Method Not Allowed";
    case HTTPStatusTooManyRequests: return @"Too Many Requests";
    case HTTPStatusInternalServerError: return @"Internal Server Error";
    case HTTPStatusServiceUnavailable: return @"Service Unavailable";
    }
}


static void set_header(
    CFHTTPMessageRef message, NSString *name, NSString *value
)
{
    CFHTTPMessageSetHeaderFieldValue(
        message, (__bridge CFStringRef)name, (__bridge CFStringRef)value
    );
}


// CFHTTPMessage writes header values as Latin-1 and cuts a value short at the
// first character Latin-1 lacks, such as the curly apostrophe in "Don’s Mac".
// Presenting each UTF-8 byte as a Latin-1 character puts UTF-8 on the wire.
static NSString *utf8_header_value(NSString *value)
{
    NSData *utf8 = [value dataUsingEncoding:NSUTF8StringEncoding];
    return [[NSString alloc] initWithData:utf8
                                 encoding:NSISOLatin1StringEncoding];
}


// A line break in a header value makes CFHTTPMessage drop every header.
static NSString *without_control_characters(NSString *value)
{
    NSArray<NSString *> *parts =
        [value componentsSeparatedByCharactersInSet:NSCharacterSet
                                                        .controlCharacterSet];
    return [parts componentsJoinedByString:@""];
}


static CFHTTPMessageRef create_response_message(
    NSString *serverName,
    HTTPStatus status,
    NSString *contentType,
    unsigned long long contentLength,
    BOOL closesConnection
)
{
    CFHTTPMessageRef message = CFHTTPMessageCreateResponse(
        NULL,
        status,
        (__bridge CFStringRef)status_description(status),
        kCFHTTPVersion1_1
    );
    set_header(
        message,
        @"Server",
        utf8_header_value(without_control_characters(serverName))
    );
    set_header(message, @"Content-Type", contentType);
    set_header(
        message,
        @"Content-Length",
        [NSString stringWithFormat:@"%llu", contentLength]
    );
    if (closesConnection) set_header(message, @"Connection", @"close");
    return message;
}


static NSData *serialize_and_release(CFHTTPMessageRef message)
{
    NSData *serialized =
        CFBridgingRelease(CFHTTPMessageCopySerializedMessage(message));
    CFRelease(message);
    return serialized;
}


NSData *makeHTTPResponse(
    NSString *serverName,
    HTTPStatus status,
    NSString *contentType,
    NSData *body,
    BOOL closesConnection
)
{
    CFHTTPMessageRef message = create_response_message(
        serverName, status, contentType, body.length, closesConnection
    );
    CFHTTPMessageSetBody(message, (__bridge CFDataRef)body);
    return serialize_and_release(message);
}


NSData *makeHTTPTextResponse(
    NSString *serverName,
    HTTPStatus status,
    NSString *text,
    BOOL closesConnection
)
{
    return makeHTTPResponse(
        serverName,
        status,
        @"text/plain;charset=UTF-8",
        [text dataUsingEncoding:NSUTF8StringEncoding],
        closesConnection
    );
}


NSData *makeHTTPResponseHeader(
    NSString *serverName,
    HTTPStatus status,
    NSString *contentType,
    unsigned long long contentLength,
    BOOL closesConnection
)
{
    return serialize_and_release(create_response_message(
        serverName, status, contentType, contentLength, closesConnection
    ));
}


#endif
