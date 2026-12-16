#import "AppDelegate-macOS.h"

#if TARGET_OS_OSX
#import "AudioReal.h"
#import "ClockReal.h"
#import "DemoMode.h"
#import "FileSystemReal.h"
#import "MainMenu.h"
#import "MainWindowController.h"
#import "MusicLibraryStore.h"
#import "NetworkReal.h"
#import "NowPlayingReal.h"
#import "Player.h"
#import "PreferencesReal.h"
#import "RootOption.h"
#import "SettingsWindowController.h"

@implementation AppDelegate {
    id<Audio> _audio;
    id<Clock> _clock;
    id<FileSystem> _fileSystem;
    id<Network> _network;
    id<NowPlaying> _nowPlaying;
    id<Preferences> _preferences;

    MusicLibraryStore *_store;
    Player *_player;
    MainWindowController *_Nullable _mainWindowController;
    SettingsWindowController *_Nullable _settingsWindowController;
}

- (instancetype)init;
{
    self = [super init];
    if (!self) return nil;

    _audio = [AudioReal new];
    _clock = [ClockReal new];
    _fileSystem = [FileSystemReal new];
    _network = [NetworkReal new];
    if (isDemoMode()) {
        _audio = demoAudioWrapping(_audio);
        _fileSystem = demoFileSystemWrapping(_fileSystem);
    }
    _nowPlaying = [NowPlayingReal new];
    _preferences = [PreferencesReal new];

    _store = [[MusicLibraryStore alloc] initWithFileSystem:_fileSystem
                                               preferences:_preferences];
    _store.rootOverrideURL = rootOptionURL(NSProcessInfo.processInfo.arguments);
    _player = [[Player alloc] initWithAudio:_audio nowPlaying:_nowPlaying];

    return self;
}

- (MainWindowController *)mainWindowController
{
    if (!_mainWindowController) {
        _mainWindowController =
            [[MainWindowController alloc] initWithStore:_store
                                                 player:_player
                                             fileSystem:_fileSystem
                                                network:_network
                                                  clock:_clock];
    }
    return _mainWindowController;
}

- (SettingsWindowController *)settingsWindowController
{
    if (!_settingsWindowController) {
        _settingsWindowController =
            [[SettingsWindowController alloc] initWithStore:_store];
    }
    return _settingsWindowController;
}

- (void)applicationWillFinishLaunching:(NSNotification *)notification
{
    NSWindow.allowsAutomaticWindowTabbing = NO;
    NSApp.mainMenu = makeMainMenu(self, @selector(showSettings:));
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification
{
    [_store loadInBackground];
    [self.mainWindowController showWindow:nil];
}

- (BOOL)applicationSupportsSecureRestorableState:(NSApplication *)app
{
    return YES;
}

- (void)showSettings:(nullable id)sender
{
    [self.settingsWindowController showWindow:sender];
}

@end
#endif
