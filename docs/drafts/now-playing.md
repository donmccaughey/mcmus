# Integrate iOS playback with system audio controls

## Context

On a real iOS device MC Mus plays audio, but the system does not treat it as
the Now Playing app: the lock screen and Control Center widget stay on "Not
Playing", there is no way to send the audio to AirPlay, headphone and CarPlay
buttons do nothing, and playback stops when the app is backgrounded or the
device locks.

What exists today:

- `AudioReal` sets the `AVAudioSessionCategoryPlayback` category in `init` and
  activates the session in `play:from:thenPlay:`. That part is correct.
- `src/app/Info.plist` has no `UIBackgroundModes`.
- Nothing in the project uses `MPRemoteCommandCenter`,
  `MPNowPlayingInfoCenter` or `AVRoutePickerView`.
- Nothing observes audio session interruptions or route changes, so after a
  phone call `Player.isPlaying` stays `YES` while the audio is paused.

iOS only makes an app eligible to be the Now Playing app when it has a
non-mixable audio session and at least one remote command handler. The missing
handlers are why the widget is empty, and the widget's AirPlay button only
routes the Now Playing app, which is why AirPlay is unavailable.

## Decisions

- **iOS only.** The Mac app is unchanged. `MediaPlayer` exists on macOS, so
  the new wrapper and model class compile for both platforms and the model
  tests run under `make check` on macOS, but only `AppDelegate-iOS.m` creates
  them. Wiring the Mac app up later (media keys, Control Center) would also
  need `MPNowPlayingInfoCenter.playbackState`, which macOS requires and iOS
  ignores.
- **MediaPlayer goes behind a wrapper.** A `MediaControls` protocol in
  `src/wrappers/` with `MediaControlsReal` and `MediaControlsFake`, following
  `docs/wrappers-for-testing.md`. It takes strings and numbers, not `Track`,
  because wrappers do not import the model.
- **A model class connects `Player` to the wrapper.** `NowPlaying` in
  `src/model/` observes the player and queue, publishes metadata and routes
  remote commands to `Player`. It is tested with `AudioFake` and
  `MediaControlsFake`. `AudioReal` stays ignorant of tracks and metadata.
- **Pause is `Player.stop`.** `stop` already records `timeIndex` and `play`
  resumes from it, so the remote pause, stop and toggle commands need no new
  player behaviour.
- **No seeking.** `Player` has no seek, so `changePlaybackPositionCommand` and
  the skip-interval and seek commands are explicitly disabled. The widget
  shows progress but its scrubber is inert.
- **Session and interruption handling stay in `AudioReal`**, surfaced through
  new callbacks on the `Audio` protocol, since they are `AVAudioSession`
  facts.
- **Elapsed time is published on events, not ticks.** The system extrapolates
  from elapsed time and playback rate, so `NowPlaying` publishes on track
  change, play, stop and restart only.
- **Placeholder names are not published.** When a track's album or artist is
  `Track.noAlbum` or `Track.noArtist`, that key is left out rather than
  showing "(no album)" on the lock screen.
- **Out of scope:** artwork (`Track` carries none; it would come from
  `AVMetadataItem` later), seeking, and the Mac app.

## Open question

Where the in-app AirPlay button goes (step 7). `PlayerPanelView-iOS` centres
three fixed-width buttons. The proposal is an `AVRoutePickerView` pinned to the
panel's trailing margin, vertically centred on the buttons, leaving the three
transport buttons centred. Steps 1 to 6 do not depend on the answer, and the
Control Center widget provides AirPlay without it.

## Design

### `MediaControls` wrapper (`src/wrappers/`)

    @protocol MediaControls <NSObject>

    @property (nonatomic, copy, nullable) void (^onPlay)(void);
    @property (nonatomic, copy, nullable) void (^onPause)(void);
    @property (nonatomic, copy, nullable) void (^onTogglePlayPause)(void);
    @property (nonatomic, copy, nullable) void (^onNextTrack)(void);
    @property (nonatomic, copy, nullable) void (^onPreviousTrack)(void);

    - (void)showTrackName:(NSString *)trackName
               artistName:(nullable NSString *)artistName
                albumName:(nullable NSString *)albumName
                 duration:(NSTimeInterval)duration
                  elapsed:(NSTimeInterval)elapsed
                isPlaying:(BOOL)isPlaying;
    - (void)showNothing;

    @end

`MediaControlsReal`:

- In `init`, adds a target to `playCommand`, `pauseCommand`, `stopCommand`
  (calls `onPause`), `togglePlayPauseCommand`, `nextTrackCommand` and
  `previousTrackCommand`. Each handler calls its block and returns
  `MPRemoteCommandHandlerStatusSuccess`.
- Sets `enabled = NO` on `changePlaybackPositionCommand`,
  `skipForwardCommand`, `skipBackwardCommand`, `seekForwardCommand` and
  `seekBackwardCommand`.
- `show…` builds `nowPlayingInfo` from `MPMediaItemPropertyTitle`,
  `MPMediaItemPropertyArtist`, `MPMediaItemPropertyAlbumTitle`,
  `MPMediaItemPropertyPlaybackDuration` (omitted when the duration is 0),
  `MPNowPlayingInfoPropertyElapsedPlaybackTime` and
  `MPNowPlayingInfoPropertyPlaybackRate` (1.0 or 0.0).
- `showNothing` sets `nowPlayingInfo` to `nil`.

`MediaControlsFake` records the calls and has methods to fire each command.

### `NowPlaying` (`src/model/`)

    - (instancetype)initWithPlayer:(Player *)player
                     mediaControls:(id<MediaControls>)mediaControls;

- Observes `Player.didChangeNotification` and `Queue.didChangeNotification`
  (on `player.queue`) and publishes once at init.
- Publishing: with a current track, `show…` with the track's names,
  `player.timeIndex`, `player.isPlaying` and the duration from step 6; with an
  empty queue, `showNothing`.
- Commands: `onPlay` calls `play`; `onPause` calls `stop`; `onTogglePlayPause`
  calls one or the other by `isPlaying`; `onNextTrack` calls `next`;
  `onPreviousTrack` calls `back`.

`AppDelegate-iOS` owns one `NowPlaying` created after `_player`, in demo mode
as well.

### `Player` changes

- `back` posts `Player.didChangeNotification`. Today it resets `timeIndex` and
  posts nothing, so the published elapsed time would be stale after a
  restart. The header comment widens to "posted when `isPlaying` changes or
  the current track restarts". The existing views' `update` methods are cheap
  and idempotent.
- `next`, a finished track and `clear` already post
  `Queue.didChangeNotification` after `timeIndex` is reset, so they need no
  change.
- Interruption handling (step 5): an interruption that begins while playing
  does what `stop` does and remembers that it did. An interruption that ends
  with "should resume" calls `play` only if the interruption is what stopped
  playback and nothing has started or stopped it since. A lost output device
  does what `stop` does and is never resumed.

### `Audio` protocol changes

    @property (nonatomic, copy, nullable) void (^onInterruptionBegan)(void);
    @property (nonatomic, copy, nullable) void (^onInterruptionEnded)
        (BOOL shouldResume);
    @property (nonatomic, copy, nullable) void (^onOutputDeviceLost)(void);
    @property (nonatomic, copy, nullable) void (^onTrackDurationChanged)
        (NSTimeInterval duration);
    @property (nonatomic, readonly) NSTimeInterval trackDuration;

- `AudioReal` (iOS only, inside `#if TARGET_OS_IOS`) observes
  `AVAudioSessionInterruptionNotification` and
  `AVAudioSessionRouteChangeNotification` (reason
  `AVAudioSessionRouteChangeReasonOldDeviceUnavailable`) and calls the
  blocks on the main queue.
- `AudioReal` sets the category with
  `AVAudioSessionRouteSharingPolicyLongFormAudio`, the policy Music and
  Podcasts use, which gives AirPlay 2 routing.
- `trackDuration` is 0 until the current item's duration is known.
  `AVPlayerItem.duration` is indefinite until the item is ready, so
  `AudioReal` key-value observes the current item's `duration` and calls
  `onTrackDurationChanged`. `Player` exposes it as `currentTrackDuration` and
  posts `didChangeNotification` when it changes.
- `AudioDemo` forwards the new properties to the audio it wraps, as it does
  the existing two. `AudioFake` gains `beginInterruption`,
  `endInterruptionShouldResume:`, `loseOutputDevice` and a settable
  `trackDuration` that fires the block.

## Steps

Every step builds for both platforms and passes `make check`. New `.h`/`.m`
files are added to the right `membershipExceptions` sets in the pbxproj
(wrappers, `wrappers-fakes`, `model`, `model-tests`).

1. **Requirements.** Add a section to `docs/requirements.md` covering
   background playback, the Now Playing widget and its commands, AirPlay,
   interruptions and output device loss on iOS.
2. **Background audio and route policy.** Add `UIBackgroundModes` with
   `audio` to `src/app/Info.plist` (ignored on macOS, like the scene manifest
   already there). Switch `AudioReal` to the long-form route sharing policy.
   Device check: playback continues with the device locked and advances to
   the next queued track.
3. **`Player.back` posts.** Update `PlayerTests` notification counts.
4. **`MediaControls` wrapper.** Protocol, `MediaControlsReal`,
   `MediaControlsFake`.
5. **`NowPlaying`.** The model class with `NowPlayingTests`, created in
   `AppDelegate-iOS`. Device check: the widget shows track, artist and album;
   play, pause, next and previous work from the lock screen, Control Center
   and headphones; the widget's AirPlay button routes the audio.
6. **Interruptions and device loss.** `Audio` callbacks, `AudioReal`
   observers, `Player` handling, `AudioFake` and `AudioDemo` updates, tests
   in `PlayerTests` and `AudioDemoTests`. Device check below.
7. **Duration.** `trackDuration` through `Audio`, `Player` and `NowPlaying`,
   with tests. Device check: the widget shows a progress bar that tracks
   playback and resets on back and next.
8. **In-app AirPlay button.** `AVRoutePickerView` in `PlayerPanelView-iOS`,
   placed per the open question. Check both orientations and iPad in the
   simulator for layout, and the route sheet on a device.

Steps 2 to 5 are the minimum that fixes the reported problem. Steps 6 to 8 are
independent of one another.

## Verification on a device

The simulator's Now Playing and AirPlay behaviour is unreliable, so these are
checked on a real device, with a queue of at least three tracks:

- Lock the device while playing: audio continues, the lock screen shows the
  track, and the next track's metadata appears when the first finishes.
- Pause from the lock screen, wait a minute, play: playback resumes from the
  same position and the in-app button shows the right state when the app is
  reopened.
- Next and previous from Control Center and from headphone buttons.
- Play the last track to its end: the widget shows it stopped, and clearing
  the queue empties the widget.
- Select an AirPlay speaker from Control Center and from the in-app button.
- Receive a phone call or start Siri while playing: the play button shows
  "Play" during the interruption and playback resumes afterwards.
- Start a timer alarm or another music app while playing: MC Mus stops and
  does not resume on its own.
- Disconnect Bluetooth headphones while playing: playback stops rather than
  moving to the speaker, and the app shows "Play".
- Demo mode: the widget shows the demo track names while the demo clip plays.

## Things to confirm while implementing

- That the long-form policy does not change how `setActive:` behaves when
  playback starts from a remote command with the app in the background.
- That key-value observing `AVPlayerItem.duration` fires for the queued next
  item once it becomes current, not only for the first item.
- That an interruption arriving while the app is suspended is delivered as
  "began" on resume, and that `Player` ends up stopped in that case.
