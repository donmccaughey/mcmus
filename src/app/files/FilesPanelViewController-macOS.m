#import "FilesPanelViewController-macOS.h"

#if TARGET_OS_OSX
#import "EmptyStateView-macOS.h"
#import "FileSharing.h"
#import "FileSystem.h"
#import "FilesTreeView.h"
#import "NSStackView+SeparatedRows.h"
#import "NSView+FillingSubview.h"
#import "PanelView-macOS.h"
#import "ShareStatusBarView.h"

// The Bonjour share name usually matches, but Bonjour changes it to settle a
// name conflict.
static NSString *device_name(void)
{
    return NSHost.currentHost.localizedName
        ?: NSProcessInfo.processInfo.hostName;
}

@implementation FilesPanelViewController {
    MusicLibraryStore *_store;
    id<FileSystem> _fileSystem;
    id<Network> _network;
    id<Clock> _clock;
    FileSharing *_fileSharing;
    NSButton *_findButton;
    EmptyStateView *_emptyFilesView;
    FilesTreeView *_treeView;
    ShareStatusBarView *_shareStatusBar;
    PanelView *_panelView;
}

- (instancetype)initWithStore:(MusicLibraryStore *)store
                   fileSystem:(id<FileSystem>)fileSystem
                      network:(id<Network>)network
                        clock:(id<Clock>)clock
{
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _store = store;
        _fileSystem = fileSystem;
        _network = network;
        _clock = clock;
        _fileSharing = [self makeFileSharing];
        _findButton = [NSButton buttonWithTitle:@"Find" target:nil action:nil];
        _emptyFilesView = [[EmptyStateView alloc] initWithTitle:@"No music"
                                                    systemImage:@"folder"
                                                    description:@""];
        _treeView = [[FilesTreeView alloc] init];
        _panelView = [[PanelView alloc] initWithTitle:@"Files"
                                            accessory:_findButton];
        [NSNotificationCenter.defaultCenter
            addObserver:self
               selector:@selector(replaceFileSharing)
                   name:MusicLibraryStore
                            .musicRootDirectoryDidChangeNotification
                 object:store];
    }
    return self;
}

- (void)replaceFileSharing
{
    [self retireFileSharing:_fileSharing];
    _fileSharing = [self makeFileSharing];
    _shareStatusBar.fileSharing = _fileSharing;
}

// A failed lookup leaves the working directory nil, which file sharing
// reports as an error when the share is started.
- (FileSharing *)makeFileSharing
{
    NSURL *workingDirectoryURL =
        [_fileSystem getApplicationSupportDirectoryURLAndReturnError:NULL];
    return [[FileSharing alloc]
        initWithMusicRootDirectoryURL:_store.musicRootDirectory.url
                  workingDirectoryURL:workingDirectoryURL
                           serverName:device_name()
                           fileSystem:_fileSystem
                              network:_network
                                clock:_clock];
}

// A share that is still starting ignores stop, so a root change during
// snapshot creation would otherwise leave a snapshot that nothing removes.
- (void)retireFileSharing:(FileSharing *)fileSharing
{
    if (fileSharing.isChanging) {
        __block id observer = [NSNotificationCenter.defaultCenter
            addObserverForName:FileSharing.didChangeNotification
                        object:fileSharing
                         queue:nil
                    usingBlock:^(NSNotification *notification) {
                        [NSNotificationCenter.defaultCenter
                            removeObserver:observer];
                        [self retireFileSharing:fileSharing];
                    }];
        return;
    }
    [fileSharing stop];
}

- (void)loadView
{
    _findButton.bezelStyle = NSBezelStylePush;
    _findButton.controlSize = NSControlSizeRegular;
    NSView *filesBody = [[NSView alloc] init];
    [filesBody addFillingSubview:_emptyFilesView];
    [filesBody addFillingSubview:_treeView];
    _shareStatusBar =
        [[ShareStatusBarView alloc] initWithFileSharing:_fileSharing];
    [_panelView setContent:[NSStackView bodyOverFooter:filesBody
                                                footer:_shareStatusBar]];
    self.view = _panelView;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    [NSNotificationCenter.defaultCenter
        addObserver:self
           selector:@selector(update)
               name:MusicLibraryStore.libraryDidChangeNotification
             object:_store];
    [self update];
}

- (void)update
{
    MusicLibrary *library = _store.library;
    _findButton.enabled = !library.isEmpty;
    _shareStatusBar.libraryIsEmpty = library.isEmpty;
    _emptyFilesView.hidden = !library.isEmpty;
    _treeView.hidden = library.isEmpty;
    if (library.isEmpty) {
        _emptyFilesView.descriptionText = _store.loadDidFail
            ? @"The music library did not load."
            : @"The music library is empty.";
    } else {
        [_treeView setLibrary:library];
    }
}

@end
#endif
