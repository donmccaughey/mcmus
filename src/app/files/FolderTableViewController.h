#import <TargetConditionals.h>

#if TARGET_OS_IOS
#import <UIKit/UIKit.h>

#import "Folder.h"
#import "Player.h"

NS_ASSUME_NONNULL_BEGIN

@interface FolderTableViewController : UITableViewController

- (instancetype)initWithFolder:(Folder *)folder
                        player:(Player *)player
                        onSync:(void (^)(void))onSync NS_DESIGNATED_INITIALIZER;
- (instancetype)initWithStyle:(UITableViewStyle)style NS_UNAVAILABLE;
- (instancetype)initWithNibName:(nullable NSString *)nibNameOrNil
                         bundle:(nullable NSBundle *)nibBundleOrNil
    NS_UNAVAILABLE;
- (nullable instancetype)initWithCoder:(NSCoder *)coder NS_UNAVAILABLE;

@end

NS_ASSUME_NONNULL_END
#endif
