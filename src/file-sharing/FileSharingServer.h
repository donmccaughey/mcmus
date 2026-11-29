#import <TargetConditionals.h>
#if TARGET_OS_OSX


#import <Foundation/Foundation.h>


@class Manifest;
@protocol Clock;
@protocol FileSystem;
@protocol Network;


NS_ASSUME_NONNULL_BEGIN


typedef NS_ENUM(NSInteger, FileSharingServerState) {
    FileSharingServerStateWaitingForClient,
    FileSharingServerStateClientConnected,
    FileSharingServerStateClientLingering,
};


// Runs on the run loop of the thread that starts it, which is also where its
// blocks run.
@interface FileSharingServer : NSObject

@property (nonatomic, readonly) FileSharingServerState state;
// Zero unless the server is started.
@property (nonatomic, readonly) uint16_t port;
// Runs with the name Bonjour advertises the server under, and again if
// Bonjour renames it after a name conflict.
@property (nonatomic, copy, nullable) void (^onAdvertised)(NSString *shareName);
@property (nonatomic, copy, nullable) void (^onWaitingForClient)(void);
@property (nonatomic, copy, nullable) void (^onClientConnected)
    (NSString *deviceName);

- (instancetype)initWithNetwork:(id<Network>)network
                          clock:(id<Clock>)clock
                     fileSystem:(id<FileSystem>)fileSystem
                       manifest:(Manifest *)manifest
          musicLibraryDirectory:(NSURL *)musicLibraryDir
                   snapshotTime:(time_t)snapshotTime
                     serverName:(NSString *)serverName
    NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;

- (BOOL)startAndReturnError:(NSError **)error;
- (void)stop;

@end


NS_ASSUME_NONNULL_END


#endif
