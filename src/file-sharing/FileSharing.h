#import <TargetConditionals.h>
#if TARGET_OS_OSX


#import <Foundation/Foundation.h>


@protocol Clock;
@protocol FileSystem;
@protocol Network;


NS_ASSUME_NONNULL_BEGIN


typedef NS_ENUM(NSInteger, FileSharingState) {
    FileSharingStateOff,
    FileSharingStateStarting,
    FileSharingStateSharing,
    FileSharingStateStopping,
};


@interface FileSharing : NSObject

@property (class, nonatomic, readonly) NSNotificationName didChangeNotification;

@property (nonatomic, readonly) FileSharingState state;
@property (nonatomic, readonly) BOOL isSharing;
@property (nonatomic, readonly) BOOL isChanging;
@property (nonatomic, readonly, nullable) NSError *error;

// Both are zero except while starting, once the snapshot has been taken and
// track metadata is being loaded from it.
@property (nonatomic, readonly) NSUInteger metadataTracksLoaded;
@property (nonatomic, readonly) NSUInteger metadataTotalTracks;

// The name of the device being served, or nil while sharing is off or the
// server is waiting for a client.
@property (nonatomic, readonly, copy, nullable) NSString *connectedDeviceName;

// The port the server is listening on, or zero unless sharing.
@property (nonatomic, readonly) uint16_t port;

// The name Bonjour advertises the server under, or nil until Bonjour has
// registered it and whenever sharing is off.
@property (nonatomic, readonly, copy, nullable) NSString *shareName;

// The snapshot and the manifest CSV are placed inside the working directory;
// the working directory itself is never removed.
- (instancetype
)initWithMusicRootDirectoryURL:(nullable NSURL *)musicRootDirectoryURL
           workingDirectoryURL:(nullable NSURL *)workingDirectoryURL
                    serverName:(NSString *)serverName
                    fileSystem:(id<FileSystem>)fileSystem
                       network:(id<Network>)network
                         clock:(id<Clock>)clock NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;

- (void)start;
- (void)startWithCompletion:(nullable void (^)(void))completion;
- (void)stop;
- (void)stopWithCompletion:(nullable void (^)(void))completion;

@end


NS_ASSUME_NONNULL_END


#endif
