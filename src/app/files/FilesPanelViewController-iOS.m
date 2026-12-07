#import "FilesPanelViewController-iOS.h"

#if TARGET_OS_IOS
#import "DemoMode.h"
#import "EmptyStateView-iOS.h"
#import "FilesTableStackController.h"
#import "PanelView-iOS.h"
#import "SyncStatusView-iOS.h"
#import "SyncText.h"
#import "UIButton+Bordered.h"

static UIAlertController *makeOKAlert(
    NSString *title, NSString *message, void (^onOK)(void)
)
{
    UIAlertController *alert = [UIAlertController
        alertControllerWithTitle:title
                         message:message
                  preferredStyle:UIAlertControllerStyleAlert];
    UIAlertAction *ok =
        [UIAlertAction actionWithTitle:@"OK"
                                 style:UIAlertActionStyleDefault
                               handler:^(UIAlertAction *action) { onOK(); }];
    [alert addAction:ok];
    alert.preferredAction = ok;
    return alert;
}

static UIAlertController *makeConfirmAlert(
    NSString *title, NSString *message, void (^onOK)(void)
)
{
    UIAlertController *alert = [UIAlertController
        alertControllerWithTitle:title
                         message:message
                  preferredStyle:UIAlertControllerStyleAlert];
    UIAlertAction *cancel =
        [UIAlertAction actionWithTitle:@"Cancel"
                                 style:UIAlertActionStyleCancel
                               handler:nil];
    [alert addAction:[UIAlertAction
                         actionWithTitle:@"OK"
                                   style:UIAlertActionStyleDefault
                                 handler:^(UIAlertAction *action) { onOK(); }]];
    [alert addAction:cancel];
    alert.preferredAction = cancel;
    return alert;
}

@implementation FilesPanelViewController {
    MusicLibraryStore *_store;
    Player *_player;
    SyncFlow *_syncFlow;
    EmptyStateView *_emptyFilesView;
    SyncStatusView *_findingSharesView;
    SyncStatusView *_syncingView;
    FilesTableStackController *_filesTableStack;
    UIButton *_syncButton;
    PanelView *_panelView;
    SyncPhase _alertedPhase;
}

- (instancetype)initWithStore:(MusicLibraryStore *)store
                       player:(Player *)player
                     syncFlow:(SyncFlow *)syncFlow
{
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _store = store;
        _player = player;
        _syncFlow = syncFlow;
        _emptyFilesView = [[EmptyStateView alloc] initWithTitle:@"No music"
                                                    systemImage:@"folder"
                                                    description:@""];
        _findingSharesView = [[SyncStatusView alloc]
            initWithTitle:@"Finding file shares"
              description:@"Finding file share servers."];
        _syncingView = [[SyncStatusView alloc] initWithTitle:@"Syncing files"
                                                 description:@""];
        __weak typeof(self) weakSelf = self;
        void (^onSync)(void) = ^{ [weakSelf sync]; };
        _filesTableStack =
            [[FilesTableStackController alloc] initWithPlayer:player
                                                       onSync:onSync];
        _syncButton = [UIButton
            borderedWithTitle:@"Sync"
                primaryAction:[UIAction actionWithHandler:^(UIAction *action) {
                    onSync();
                }]];
        _panelView = [[PanelView alloc] initWithTitle:@"Files"
                                            accessory:_syncButton];
    }
    return self;
}

- (void)loadView
{
    self.view = _panelView;
    [self addChildViewController:_filesTableStack];
    [_filesTableStack didMoveToParentViewController:self];
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    [NSNotificationCenter.defaultCenter
        addObserver:self
           selector:@selector(update)
               name:MusicLibraryStore.libraryDidChangeNotification
             object:_store];
    [NSNotificationCenter.defaultCenter
        addObserver:self
           selector:@selector(update)
               name:SyncFlow.didChangeNotification
             object:_syncFlow];
    [self update];
}

- (void)update
{
    SyncPhase phase = _syncFlow.phase;
    _syncButton.enabled = phase == SyncPhaseIdle && !isDemoMode();
    switch (phase) {
    case SyncPhaseIdle: [self showLibrary]; break;
    case SyncPhaseFinding:
    case SyncPhaseFindingFailed:
    case SyncPhaseNoSharesFound:
    case SyncPhaseChoosingShare:
        _panelView.showsTitle = YES;
        [_panelView setContent:_findingSharesView];
        break;
    case SyncPhaseSyncing:
    case SyncPhaseSyncFailed:
    case SyncPhaseReloading:
        _panelView.showsTitle = YES;
        _syncingView.descriptionText = [self syncingDescription];
        [_panelView setContent:_syncingView];
        break;
    }
    [self alertOnEntering:phase];
    [self keepAwakeWhile:phase == SyncPhaseSyncing];
}

// The system suspends the app soon after the device locks, which stalls the
// sync's downloads.
- (void)keepAwakeWhile:(BOOL)syncing
{
    UIApplication.sharedApplication.idleTimerDisabled = syncing;
}

- (void)showLibrary
{
    MusicLibrary *library = _store.library;
    if (library.isEmpty) {
        _emptyFilesView.descriptionText = _store.loadDidFail
            ? @"The music library did not load."
            : @"The music library is empty.";
        _panelView.showsTitle = YES;
        [_panelView setContent:_emptyFilesView];
    } else {
        // The root folder table's navigation bar already shows the
        // "Files" title and a sync button, so the panel title would
        // duplicate them.
        _panelView.showsTitle = NO;
        [_filesTableStack setRootFolder:library.rootFolder];
        [_panelView setContent:_filesTableStack.view];
    }
}

- (NSString *)syncingDescription
{
    NSString *fileShareName = _syncFlow.selectedFileShare.serviceName ?: @"";
    NSUInteger total = _syncFlow.modifiedTracksTotal;
    if (!total) {
        return SyncingDescription(fileShareName);
    }
    NSUInteger percent = SyncedPercent(_syncFlow.modifiedTracksSubtotal, total);
    return SyncedDescription(percent, fileShareName);
}

- (void)sync
{
    switch (SyncConfirmationFor(_player.isPlaying, _player.queue.isEmpty)) {
    case SyncConfirmationNone: [_syncFlow findFileShares]; break;
    case SyncConfirmationClear: [self confirmClearingQueue]; break;
    case SyncConfirmationStopAndClear:
        [self confirmStoppingAndClearingQueue];
        break;
    }
}

- (void)confirmClearingQueue
{
    Player *player = _player;
    SyncFlow *syncFlow = _syncFlow;
    [self present:makeConfirmAlert(
                      @"Clear Queue",
                      @"Clear the queue before syncing?",
                      ^{
                          [player clear];
                          [syncFlow findFileShares];
                      }
                  )];
}

- (void)confirmStoppingAndClearingQueue
{
    Player *player = _player;
    SyncFlow *syncFlow = _syncFlow;
    [self present:makeConfirmAlert(
                      @"Stop and Clear Queue",
                      @"Stop playback and clear the queue before syncing?",
                      ^{
                          [player stop];
                          [player clear];
                          [syncFlow findFileShares];
                      }
                  )];
}

// update also runs when the library changes and on each progress report,
// which must not show the alert of the current phase again.
- (void)alertOnEntering:(SyncPhase)phase
{
    if (phase == _alertedPhase) {
        return;
    }
    _alertedPhase = phase;
    SyncFlow *syncFlow = _syncFlow;
    void (^dismiss)(void) = ^{ [syncFlow dismiss]; };
    switch (phase) {
    case SyncPhaseFindingFailed:
        [self present:makeOKAlert(
                          @"Sync Error",
                          @"An error occurred while finding file shares.",
                          dismiss
                      )];
        break;
    case SyncPhaseNoSharesFound:
        [self present:makeOKAlert(
                          @"No File Shares Found",
                          @"Did not find any computers sharing files.",
                          dismiss
                      )];
        break;
    case SyncPhaseChoosingShare:
        [self present:[self makeSelectFileShareSheet]];
        break;
    case SyncPhaseSyncFailed:
        [self present:makeOKAlert(
                          @"Sync Error",
                          @"An error occurred while syncing files.",
                          dismiss
                      )];
        break;
    case SyncPhaseIdle:
    case SyncPhaseFinding:
    case SyncPhaseSyncing:
    case SyncPhaseReloading: break;
    }
}

- (UIAlertController *)makeSelectFileShareSheet
{
    SyncFlow *syncFlow = _syncFlow;
    UIAlertController *sheet = [UIAlertController
        alertControllerWithTitle:@"File Shares"
                         message:nil
                  preferredStyle:UIAlertControllerStyleActionSheet];
    for (FileShare *fileShare in syncFlow.fileShares) {
        [sheet addAction:[UIAlertAction
                             actionWithTitle:fileShare.serviceName
                                       style:UIAlertActionStyleDefault
                                     handler:^(UIAlertAction *action) {
                                         [syncFlow syncWithFileShare:fileShare];
                                     }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel"
                                              style:UIAlertActionStyleCancel
                                            handler:^(UIAlertAction *action) {
                                                [syncFlow dismiss];
                                            }]];
    [self anchorPopoverOf:sheet toCenterOf:_findingSharesView];
    return sheet;
}

// Where an action sheet shows as a popover it must have an anchor, and
// dismissing the popover runs the sheet's cancel action.
- (void)anchorPopoverOf:(UIAlertController *)sheet toCenterOf:(UIView *)view
{
    UIPopoverPresentationController *popover =
        sheet.popoverPresentationController;
    popover.sourceView = view;
    popover.sourceRect = CGRectMake(
        CGRectGetMidX(view.bounds), CGRectGetMidY(view.bounds), 0, 0
    );
    popover.permittedArrowDirections = 0;
}

- (void)present:(UIAlertController *)alert
{
    [self presentViewController:alert animated:YES completion:nil];
}

@end
#endif
