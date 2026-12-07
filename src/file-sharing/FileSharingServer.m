#import "FileSharingServer.h"

#if TARGET_OS_OSX


#import "Clock.h"
#import "FileSharingConnection.h"
#import "FileSharingConnectionLog.h"
#import "FileSystem.h"
#import "HTTPRequestParser.h"
#import "HTTPResponse.h"
#import "Manifest.h"
#import "Network.h"
#import "TarballRequest.h"
#import "TarballWriter.h"


static NSString *const serviceType = @"_mcmus._tcp";
static const NSUInteger maxConnections = 16;
static const NSUInteger maxConnectionsPerClient = 6;
static const NSTimeInterval clientTimeout = 5;
static const NSUInteger maxDeviceNameLength = 64;


// The User-Agent header is untrusted text that ends up in the user interface.
static NSString *_Nullable device_name(NSString *_Nullable userAgent)
{
    NSArray<NSString *> *parts = [userAgent
        componentsSeparatedByCharactersInSet:NSCharacterSet
                                                 .controlCharacterSet];
    NSString *name = [[parts componentsJoinedByString:@""]
        stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    if (name.length > maxDeviceNameLength) {
        NSRange kept = [name
            rangeOfComposedCharacterSequencesForRange:NSMakeRange(
                                                          0, maxDeviceNameLength
                                                      )];
        name = [name substringWithRange:kept];
    }
    return name.length ? name : nil;
}


static NSString *_Nullable allowed_method(NSString *path)
{
    if ([path isEqual:@"/manifest"]) return @"GET";
    if ([path isEqual:@"/files"]) return @"POST";
    return nil;
}


static NSData *_Nullable next_tarball_buffer(TarballWriter *writer)
{
    NSError *error = nil;
    NSData *buffer = [writer nextBufferAndReturnError:&error];
    if (!buffer) {
        os_log_error(
            fileSharingServerLog(), "Tarball failed: %{public}@", error
        );
    }
    return buffer;
}


@interface FileSharingServer () <FileSharingConnectionDelegate>
@end


@implementation FileSharingServer {
    id<Network> _network;
    id<Clock> _clock;
    id<FileSystem> _fileSystem;
    Manifest *_manifest;
    NSURL *_musicLibraryDir;
    time_t _snapshotTime;
    NSString *_serverName;
    id<NetworkListener> _Nullable _listener;
    id<NetworkAdvertisement> _Nullable _advertisement;
    NSMutableArray<FileSharingConnection *> *_connections;
    NSMapTable<FileSharingConnection *, FileSharingConnectionLog *>
        *_connectionLogs;
    NSUInteger _lastConnectionID;
    NSString *_Nullable _clientAddress;
    NSString *_Nullable _deviceName;
    id<ClockTimer> _Nullable _clientTimeoutTimer;
}


- (instancetype)initWithNetwork:(id<Network>)network
                          clock:(id<Clock>)clock
                     fileSystem:(id<FileSystem>)fileSystem
                       manifest:(Manifest *)manifest
          musicLibraryDirectory:(NSURL *)musicLibraryDir
                   snapshotTime:(time_t)snapshotTime
                     serverName:(NSString *)serverName;
{
    self = [super init];
    if (!self) return nil;

    _network = network;
    _clock = clock;
    _fileSystem = fileSystem;
    _manifest = manifest;
    _musicLibraryDir = musicLibraryDir;
    _snapshotTime = snapshotTime;
    _serverName = [serverName copy];
    _connections = [NSMutableArray new];
    _connectionLogs = [NSMapTable strongToStrongObjectsMapTable];

    return self;
}


- (uint16_t)port;
{
    return _listener.port;
}


- (BOOL)startAndReturnError:(NSError **)error;
{
    _listener = [_network listenAndReturnError:error];
    if (!_listener) return NO;

    _advertisement = [_network advertiseServiceOfType:serviceType
                                                 port:_listener.port
                                                error:error];
    if (!_advertisement) {
        [_listener close];
        _listener = nil;
        return NO;
    }

    __weak typeof(self) weakSelf = self;
    _listener.onConnection =
        ^(id<NetworkConnection> connection) { [weakSelf accept:connection]; };
    _advertisement.onRegistered =
        ^(NSString *name) { [weakSelf didAdvertiseShareName:name]; };
    _advertisement.onFailed = ^(NSError *advertisementError) {
        os_log_error(
            fileSharingServerLog(),
            "Advertising failed: %{public}@",
            advertisementError
        );
    };
    os_log(fileSharingServerLog(), "Listening on port %d", _listener.port);
    [self enterWaitingForClient];
    return YES;
}


- (void)stop;
{
    [self logStop];
    [_clientTimeoutTimer cancel];
    _clientTimeoutTimer = nil;
    [_advertisement close];
    _advertisement = nil;
    [_listener close];
    _listener = nil;

    NSArray<FileSharingConnection *> *connections = [_connections copy];
    [_connections removeAllObjects];
    [_connectionLogs removeAllObjects];
    for (FileSharingConnection *connection in connections) {
        connection.delegate = nil;
        [connection close];
    }
    _clientAddress = nil;
    _deviceName = nil;
    _state = FileSharingServerStateWaitingForClient;
}


- (void)logStop;
{
    if (!_listener) return;
    [self logDeviceDisconnectedBecause:@"sharing stopped"];
    os_log(
        fileSharingServerLog(),
        "Stopped listening with %lu connections open",
        _connections.count
    );
}


- (void)logDeviceDisconnectedBecause:(NSString *)reason;
{
    if (!_deviceName) return;
    os_log(
        fileSharingServerLog(),
        "Device %{public}@ at %{public}@ disconnected: %{public}@",
        _deviceName,
        _clientAddress,
        reason
    );
}


- (void)didAdvertiseShareName:(NSString *)shareName;
{
    os_log(fileSharingServerLog(), "Advertised as %{public}@", shareName);
    if (_onAdvertised) _onAdvertised(shareName);
}


- (void)accept:(id<NetworkConnection>)connection;
{
    if (_connections.count >= maxConnections) {
        os_log_error(
            fileSharingServerLog(),
            "Connection from %{public}@ refused: %lu connections are already "
            "open",
            connection.clientAddress,
            _connections.count
        );
        [connection close];
        return;
    }
    NSUInteger clientConnectionCount =
        [self countOfConnectionsFrom:connection.clientAddress];
    BOOL isOverClientLimit = clientConnectionCount >= maxConnectionsPerClient;
    FileSharingConnection *accepted =
        [[FileSharingConnection alloc] initWithConnection:connection
                                                    clock:_clock
                                        isOverClientLimit:isOverClientLimit
                                                 delegate:self];
    [_connections addObject:accepted];
    [self logOpeningOf:accepted];
}


- (void)logOpeningOf:(FileSharingConnection *)connection;
{
    FileSharingConnectionLog *log = [[FileSharingConnectionLog alloc]
        initWithConnectionID:++_lastConnectionID];
    [_connectionLogs setObject:log forKey:connection];
    [log connectionDidOpenFrom:connection.clientAddress];
}


- (NSUInteger)countOfConnectionsFrom:(NSString *)clientAddress;
{
    NSUInteger count = 0;
    for (FileSharingConnection *connection in _connections) {
        if (connection.isOverClientLimit) continue;
        if ([connection.clientAddress isEqual:clientAddress]) ++count;
    }
    return count;
}


#pragma mark - States


- (void)enterWaitingForClient;
{
    _clientAddress = nil;
    _deviceName = nil;
    _state = FileSharingServerStateWaitingForClient;
    if (_onWaitingForClient) _onWaitingForClient();
}


- (void)enterClientConnected;
{
    _state = FileSharingServerStateClientConnected;
    if (_onClientConnected && _deviceName) _onClientConnected(_deviceName);
}


- (void)lingerIfClientHasNoActiveRequests;
{
    if (FileSharingServerStateClientConnected != _state) return;
    if ([self activeRequestCount]) return;

    _state = FileSharingServerStateClientLingering;
    __weak typeof(self) weakSelf = self;
    _clientTimeoutTimer = [_clock after:clientTimeout
                                    run:^{ [weakSelf clientDidTimeOut]; }];
}


- (void)stopLingering;
{
    [_clientTimeoutTimer cancel];
    _clientTimeoutTimer = nil;
    [self enterClientConnected];
}


// The client's idle connections are closed so that they cannot outlast its
// turn and count against the next client.
- (void)clientDidTimeOut;
{
    _clientTimeoutTimer = nil;
    [self logDeviceDisconnectedBecause:@"its requests stopped"];
    NSArray<FileSharingConnection *> *clientConnections =
        [self connectionsFromClient];
    [self enterWaitingForClient];
    for (FileSharingConnection *connection in clientConnections) {
        [connection close];
    }
}


- (NSArray<FileSharingConnection *> *)connectionsFromClient;
{
    NSString *clientAddress = _clientAddress;
    NSIndexSet *indexes = [_connections
        indexesOfObjectsPassingTest:^BOOL(
            FileSharingConnection *connection, NSUInteger index, BOOL *stop
        ) { return [connection.clientAddress isEqual:clientAddress]; }];
    return [_connections objectsAtIndexes:indexes];
}


- (BOOL)isServingClientOn:(FileSharingConnection *)connection;
{
    return !connection.isOverClientLimit &&
        [connection.clientAddress isEqual:_clientAddress];
}


- (NSUInteger)activeRequestCount;
{
    NSUInteger count = 0;
    for (FileSharingConnection *connection in _connections) {
        if (![self isServingClientOn:connection]) continue;
        if (connection.hasActiveRequest) ++count;
    }
    return count;
}


#pragma mark - Requests


- (void)respondOn:(FileSharingConnection *)connection
       withStatus:(HTTPStatus)status
             text:(NSString *)text
          closing:(BOOL)closes;
{
    [[_connectionLogs objectForKey:connection] willRespondWithStatus:status
                                                                text:text];
    [connection respond:makeHTTPTextResponse(_serverName, status, text, closes)
                closing:closes];
}


- (BOOL)didReject:(nullable HTTPRequest *)request
               on:(FileSharingConnection *)connection;
{
    NSString *rejection = nil;
    HTTPStatus status = HTTPStatusBadRequest;
    BOOL isWaiting = FileSharingServerStateWaitingForClient == _state;
    if (connection.isOverClientLimit) {
        status = HTTPStatusTooManyRequests;
        rejection = @"Too many connections";
    } else if (!request) {
        rejection = @"Invalid request";
    } else if (!isWaiting && ![connection.clientAddress isEqual:_clientAddress])
    {
        status = HTTPStatusServiceUnavailable;
        rejection = @"Max clients connected";
    } else if (!device_name(request.userAgent)) {
        rejection = @"Missing User-Agent header";
    }
    if (!rejection) return NO;

    [self respondOn:connection withStatus:status text:rejection closing:YES];
    return YES;
}


- (void)respondTo:(HTTPRequest *)request on:(FileSharingConnection *)connection;
{
    BOOL closes = request.closesConnection;
    NSString *allowedMethod = allowed_method(request.path);
    if (!allowedMethod) {
        [self respondOn:connection
             withStatus:HTTPStatusNotFound
                   text:@"Not found"
                closing:closes];
    } else if (![request.method isEqual:allowedMethod]) {
        [self respondOn:connection
             withStatus:HTTPStatusMethodNotAllowed
                   text:@"Method not allowed"
                closing:closes];
    } else if ([request.path isEqual:@"/files"]) {
        [self respondWithFilesTo:request on:connection];
    } else {
        [[_connectionLogs objectForKey:connection]
            willRespondWithStatus:HTTPStatusOK
                             text:nil];
        [connection respond:makeHTTPResponse(
                                _serverName,
                                HTTPStatusOK,
                                @"text/csv;charset=UTF-8",
                                _manifest.csv,
                                closes
                            )
                    closing:closes];
    }
}


- (void)respondWithFilesTo:(HTTPRequest *)request
                        on:(FileSharingConnection *)connection;
{
    BOOL closes = request.closesConnection;
    NSError *error = nil;
    NSArray<TarballEntry *> *entries =
        parseTarballRequest(request, _manifest, _snapshotTime, &error);
    if (!entries) {
        [self respondOn:connection
             withStatus:HTTPStatusBadRequest
                   text:error.localizedDescription
                closing:closes];
        return;
    }

    TarballWriter *writer =
        [[TarballWriter alloc] initWithBaseDirectory:_musicLibraryDir
                                             entries:entries
                                          fileSystem:_fileSystem];
    unsigned long long tarballSize = writer.tarballSize;
    if (!tarballSize) {
        os_log_error(
            fileSharingServerLog(), "Tarball size cannot be calculated"
        );
        [self respondOn:connection
             withStatus:HTTPStatusInternalServerError
                   text:@"Tarball failed"
                closing:closes];
        return;
    }

    FileSharingConnectionLog *log = [_connectionLogs objectForKey:connection];
    [log willRespondWithStatus:HTTPStatusOK text:nil];
    [log willSendTarballOfSize:tarballSize fileCount:entries.count];

    [connection respondWithHeader:makeHTTPResponseHeader(
                                      _serverName,
                                      HTTPStatusOK,
                                      @"application/x-tar",
                                      tarballSize,
                                      closes
                                  )
                       bodyLength:tarballSize
                             body:^{ return next_tarball_buffer(writer); }
                          closing:closes];
}


#pragma mark - FileSharingConnectionDelegate


- (void)connectionDidBeginRequest:(FileSharingConnection *)connection;
{
    [[_connectionLogs objectForKey:connection] requestDidBegin];
    BOOL isLingering = FileSharingServerStateClientLingering == _state;
    if (isLingering && [self isServingClientOn:connection]) {
        [self stopLingering];
    }
}


- (void)connection:(FileSharingConnection *)connection
    didReceiveRequest:(nullable HTTPRequest *)request;
{
    [[_connectionLogs objectForKey:connection] didReceiveRequest:request];
    if ([self didReject:request on:connection]) return;

    if (FileSharingServerStateWaitingForClient == _state) {
        _clientAddress = connection.clientAddress;
        _deviceName = device_name(request.userAgent);
        os_log(
            fileSharingServerLog(),
            "Device %{public}@ connected from %{public}@",
            _deviceName,
            _clientAddress
        );
        [self enterClientConnected];
    }
    [self respondTo:request on:connection];
}


- (void)connectionDidEndRequest:(FileSharingConnection *)connection;
{
    [[_connectionLogs objectForKey:connection] requestDidEnd];
    [self lingerIfClientHasNoActiveRequests];
}


- (void)connectionDidClose:(FileSharingConnection *)connection;
{
    [[_connectionLogs objectForKey:connection]
        connectionDidCloseBecause:connection.closeReason];
    [_connectionLogs removeObjectForKey:connection];
    [_connections removeObjectIdenticalTo:connection];
    [self lingerIfClientHasNoActiveRequests];
}


@end


#endif
