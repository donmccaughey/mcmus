# Requirements

This document contains requirements for "MC Mus", a cross-platform, offline
music player application. Requirements in this document are written in
[EARS][], the "easy approach to requirements syntax".

[EARS]: https://github.com/donmccaughey/ears/blob/main/ears-cheat-sheet.md

This document uses the additional pattern ON for requirements that vary
according to operating system.

    On <operating system>,
    the <system name> shall <system response>.


# Overview

MC Mus shall run on macOS and iOS; where "iOS" includes both iPhone and iPad
form factors and both iOS and iPadOS operating systems.


# Project configuration

MC Mus shall use Xcode 26 and be built on macOS 15 Sequoia.

On macOS, MC Mus shall target macOS 15 Sequoia or later.

On iOS, MC Mus shall target iOS 18 (including iPadOS 18) or later.

MC Mus shall set the app category in Xcode to "Music".

MC Mus shall use `clang-format` to apply a consistent format to the project's
Objective-C code.

MC Mus shall use the Objective-C language and follow the style guidelines in
[Objective-C Style](objective-c-style.md).

MC Mus shall use Python 3.9 or later for some scripts.

MC Mus shall use the [uv](https://pypi.org/project/uv/) package manager for
running Python scripts that have package dependencies.

On macOS, MC Mus shall use the AppKit framework for its user interface, rather
than SwiftUI or Mac Catalyst.

On macOS, MC Mus shall create all windows, views and menus programmatically and
shall not use nibs or storyboards.

On iOS, MC Mus shall use the UIKit framework for its user interface, rather
than SwiftUI.

On iOS, MC Mus shall create all scenes, windows, views and view controllers
programmatically and shall not use nibs or storyboards.

On macOS, MC Mus shall use the App Sandbox so that it can be distributed through
the Mac App Store.

On macOS, MC Mus shall request these sandbox entitlements: read-only access
to user-selected files, app-scoped security bookmarks, read-only access to
the user's Music folder and network server.

On macOS, Debug builds of MC Mus shall also request a temporary exception
entitlement for read-only access to all absolute paths, so that the `--root`
command line option can name a directory outside the sandbox.

MC Mus shall use only APIs available on the minimum deployment targets.

On iOS, MC Mus shall declare support for all four interface orientations:
portrait, portrait upside-down, landscape left and landscape right.


# General definitions

A **localized display name** is the name of a directory or file obtained from
macOS or iOS API calls like `FileManager.displayName(atPath:)`, which may differ
from the actual filesystem name of the directory or file. See the [Localized
Display Name](localized-display-name-2026-10.md) document for details.


# Project organization

The MC Mus project shall place source files for artwork and other media in the
`assets/` subdirectory.

The MC Mus project shall place documentation files in the `docs/` subdirectory.

The MC Mus project shall place functional test scripts and supporting data in
the `functional-tests/` subdirectory.

The MC Mus project shall place a small test music library in the
`functional-tests/music/` subdirectory.

The MC Mus project shall place script files in the `scripts/` subdirectory.

The MC Mus project shall place project source code in the `src/` subdirectory.


## Code organization

The MC Mus project shall organize code into static libraries that have low
coupling and high cohesion wherever practical.

The MC Mus project shall place each class, struct, function or set of related
functions that represent a significant application concept in its own code file;
Objective-C categories and extensions, C functions and small classes and structs
may share a code file when they have a single consumer.

The MC Mus project shall minimize the declarations that appear in header files
wherever practical.

The MC Mus project shall use static (internal) linkage for symbols wherever
practical.

The MC Mus project shall add the prefix `-iOS` or `-macOS` to the base name of
code files that serve the same purpose in the app but cannot be shared between
the iOS and macOS versions of the app. For example, the `MainViewController`
class in iOS inherits from `UIViewController` while in macOS it inherits from
`NSViewController`.

The MC Mus project shall create [wrapper interfaces](wrappers-for-testing.md)
for system services that are difficult to test in isolation, such as the file
system, network, audio playback, time and random number generation.


## Libraries

The MC Mus project shall place wrapper interfaces and their real implementations
in the **wrappers** library, with code and unit tests placed in the
`src/wrappers/` subdirectory.

The wrappers library shall not depend on any other library in the MC Mus
project.

The wrappers unit tests shall depend on the wrappers-fakes library.

The MC Mus project shall place the fake implementations of wrapper interfaces,
and test helpers in the **wrappers-fakes** library, with code and unit tests
placed in the `src/wrappers/` subdirectory next to the wrapper interfaces and
real implementations.

The wrappers-fakes library shall depend on the wrappers library.

The MC Mus project shall place model code in the **model** library, with code
and unit tests placed in the `src/model/` subdirectory.

The model library shall depend on the wrappers library; model unit tests shall
also depend on the wrappers-fakes library.

The MC Mus project shall place code for file system snapshots in the
**snapshot** library, with code and unit tests placed in the `src/snapshot/`
subdirectory.

The snapshot library shall depend on the wrappers library; snapshot unit tests
shall also depend on the wrappers-fakes library.

The MC Mus project shall place CSV parsing and formatting code in the **csv**
library, with code and unit tests placed in the `src/csv/` subdirectory.

The csv library shall not depend on any other library in the MC Mus project.

The MC Mus project shall place code for creating and parsing tar files in the
**tarball** library, with code and unit tests placed in the `src/tarball/`
subdirectory.

The tarball library shall depend on the wrappers library and the `libarchive`
library; tarball unit tests shall also depend on the wrappers-fakes library.

The MC Mus project shall place common code for file sharing and file syncing in
the **file-transfer** library, with code and unit tests placed in the
`src/file-transfer/` subdirectory.

The file-transfer library shall depend on the wrappers, model, csv and tarball
libraries and the `xxHash` library; file-transfer unit tests shall also depend
on the wrappers-fakes library.

The MC Mus project shall place code for file sharing in the **file-sharing**
library, with code and unit tests placed in the `src/file-sharing/`
subdirectory.

The file-sharing library shall depend on the wrappers, model, snapshot, csv,
tarball and file-transfer libraries; file-sharing unit tests shall also depend
on the wrappers-fakes library.

The MC Mus project shall place code for file syncing in the **file-syncing**
library, with code and unit tests placed in the `src/file-syncing/`
subdirectory.

The file-syncing library shall depend on the wrappers, model, csv, tarball and
file-transfer libraries; file-syncing unit tests shall also depend on the
wrappers-fakes library.


## Executables

The MC Mus project shall place **app** code, configuration, assets and
corresponding unit tests in the `src/app/` subdirectory.

The MC Mus project shall organize user interface code around major UI elements
and/or features. The primary files panel code shall live in `src/app/files/`.
Main view and main window code shall live in `src/app/main/`. The primary queue
panel code shall live in `src/app/queue/`. The settings dialog code shall live
in `src/app/settings/`. Views, controls and UI utility code shared across major
UI elements or feature shall live in `src/app/components/`.

The MC Mus project shall place code for the **share test server** in the
`src/share-test/` subdirectory.

The share test tool shall depend on the file-sharing library.

The MC Mus project shall place code for the **sync test client** in the
`src/sync-test/` subdirectory.

The sync test tool shall depend on the file-syncing library.

The MC Mus project shall place code for the **create manifest tool** in the
`src/create-manifest/` subdirectory.

The create manifest tool shall depend on the file-transfer library.


## Third-party code

The MC Mus project shall place third party source code in the `lib/`
subdirectory.

The MC Mus project shall "vendor" third party source code in the `lib/`
subdirectory.

The MC Mus project shall keep a software bill of materials (SBOM) in the file
`bom.md`, with the source URL and version of each third party source code
package.

The MC Mus project shall use the xxHash library for hashing track files for
change detection during file sharing.


### libarchive

The `libarchive` library shall use a custom Xcode target that builds libarchive
as a static library with only support for the tar format; it omits other archive
formats and compression.

The `libarchive` library shall use a custom-generated `config_mcmus.h` file,
which is stored in the `libarchive` source tree at `lib/libarchive/`. This
config should be audited and regenerated if necessary when upgrading the
`libarchive` source.

The `libarchive` library shall use a custom-generated
`archive_write_set_format_mcmus.c` file which is stored in the 'libarchive'
source tree at `lib/libarchive/`; this file contains the
`__archive_write_entry_filetype_unsupported()` function copied from
`lib/libarchive/libarchive/archive_write_set_format.c` but omits the
`archive_write_set_format()` function and supporting table that would require
including the other archive formats in the built static library. This file
should be audited and regenerated if necessary when upgrading the `libarchive`
source.


# System service wrappers

The **file system wrapper** shall wrap general file system information and
operations.

The file system wrapper shall open a file for reading and return a **file
reader**, an object that reads the contents of the file incrementally into a
buffer supplied by the caller until it reaches the end of the file or is closed.

On macOS, the file system wrapper shall wrap security-scoped bookmark creation,
resolution and access.

The **preferences wrapper** shall wrap user defaults and other settings.

The **clock wrapper** shall wrap timers and the current time, which it reports
as a `time_t` value.


## Audio wrapper

The **audio library** is collectively the set of system audio APIs used to
implement playback.

The audio library shall support gapless playback of `.mp3` and `.m4a` files.

The **audio wrapper** shall wrap the audio library, exposing high level
operations in the application domain.

The audio wrapper shall report the duration of the current track in seconds, or
zero while the audio library has not loaded the current track.


## Now playing wrapper

The **system now playing interface** is collectively the places where the system
shows the track an app is playing and offers controls for it: the lock screen,
Control Center, the macOS Now Playing menu, media keys and headset buttons.

The **now playing wrapper** shall wrap the system now playing interface.

When given the **show** command, the now playing wrapper shall show the given
track name, album name, artist name, time index and playback or stopped state
in the system now playing interface and enable its play, pause, previous track
and next track controls. It shall also show the given duration unless the
duration is zero.

When given the **clear** command, the now playing wrapper shall remove the track
from the system now playing interface and disable its controls.

While showing a track, the now playing wrapper shall report these commands from
the system now playing interface:

    - **play** when the user gives the system's play command, or its play/pause
      toggle command while the shown state is stopped
    - **stop** when the user gives the system's pause or stop command, or its
      play/pause toggle command while the shown state is playback
    - **back** when the user gives the system's previous track command
    - **next** when the user gives the system's next track command

The now playing wrapper shall not offer a control for changing the time index.


## Demo wrappers

In demo mode, MC Mus shall wrap the file system wrapper in the **demo file
system wrapper** and the audio wrapper in the **demo audio wrapper**.

The demo file system wrapper shall be created from the contents of the
`demo-data.json` file and a wrapped file system wrapper. The first JSON object
in the file with member `"type"="directory"` is the **demo root directory**;
its `"name"` member is the path of the directory, or `/` when absent.

The demo file system wrapper shall list the contents of directories inside the
demo root directory and report information about them, using all applicable
rules on the file and directory names and ignoring rules that only apply to
real directories and files: entries without names and entries whose names begin
with `.` shall be omitted; directories whose names end with the `.itlp`
extension shall be reported as packages.

The demo file system wrapper shall report the demo root directory as the music
directory.

On macOS, the demo file system wrapper shall resolve a saved security-scoped
bookmark to the demo root directory and shall grant access to the demo root
directory without the wrapped file system wrapper. A bookmark created through
the demo file system wrapper shall resolve to its own directory, so that a music
root directory chosen in demo mode is loaded from the real file system.

On iOS, the demo file system wrapper shall report the parent of the demo root
directory as the application support directory and shall create the demo root
directory and exclude it from backup without the wrapped file system wrapper.
Because the iOS music root directory is the `Music` subdirectory of the
application support directory, the demo root directory shall be named `Music`.

The demo file system wrapper shall forward all other operations, and operations
on paths outside the demo root directory, to the wrapped file system wrapper.

If the demo data cannot be parsed or contains no directory object, the demo file
system wrapper shall report the error from the operations used to locate the
music root directory.

The demo audio wrapper shall be created from the URL of the `demo-track.mp3`
file and a wrapped audio wrapper. The demo audio wrapper shall pass the demo
track URL to the wrapped audio wrapper in place of every track URL, so that
every demo track is playable, and shall forward all other operations.


# Model

The **music root directory** is the directory on the local filesystem that
MC Mus searches for music files.

On macOS, MC Mus shall save the music root directory in user defaults as a
security-scoped bookmark.

On macOS, when the saved bookmark resolves and can be accessed, MC Mus shall
start accessing the security-scoped music root directory and keep it accessible
for as long as it is the music root directory.

On macOS, when the saved bookmark resolves but is stale, MC Mus shall replace
the saved bookmark with a fresh one.

On macOS, when no bookmark is saved or the saved bookmark does not resolve or
cannot be accessed, MC Mus shall use the system music directory for the current
user as the music root directory without saving a bookmark.

On macOS, when a **root override** is given and its directory can be listed, MC
Mus shall use the root override as the music root directory in place of the
saved bookmark and the system music directory, without reading, saving or
accessing a bookmark.

On macOS, if the root override is missing or cannot be listed, MC Mus shall
locate the music root directory as if no root override were given.

On iOS, MC Mus shall use the `Music/` subdirectory of the standard application
support directory as the music root directory, creating it on launch if it does
not exist.

On iOS, MC Mus shall exclude the music root directory from backup.

A **music directory** is a directory under the music root directory that is not
hidden and is not a package.

A **music file** is a regular file with an `.mp3` or `.m4a` extension (case
insensitive) that is not hidden.


## Music library

A **music library** is an in-memory tree data structure consisting of folders
(branch nodes) and tracks (leaf nodes) that correspond to music directories and
music files in the music root directory, with a root folder for the music root
directory itself, one folder for each music directory and one track for each
music file. A music library has one property: **root folder**.

An **empty music library** is a music library where the root folder is an empty
folder.

A music library shall have a no argument initializer that creates an empty music
library.

A music library shall have a one argument initializer that takes a folder to set
as the root folder.

A music library shall have an **is empty** read-only calculated property that is
true when the root folder has no children and false otherwise.

A **load result** is the value returned by a load function. A load result has
these properties: **library** is the music library that was loaded; **errors**
is the list of errors encountered while loading, which is empty when loading
succeeded completely.

MC Mus shall have a **load music library** function that is called with the path
of the music root directory.

The load music library function shall create a root folder with folders and
tracks created by walking the given music root directory and return a load
result containing a new music library initialized with the root folder.

The load music library function shall omit any folder from the tree (other than
the root folder) which has no tracks that are direct children or descendents.

If it cannot list the music root directory, the load music library function
shall return a load result containing an empty music library and the error.

If it encounters an error while walking a subdirectory or file, the load music
library function shall add the error to the load result and continue walking.


## Folder

A **folder** is a branch node of the music library that corresponds to a
directory. A folder has these properties: **path** is the absolute path of the
corresponding directory or `nil` for an empty folder; **name** is the localized
display name of the directory or "Files" for the root folder; **children** is
the list of folders and tracks that belong to the folder.

An **empty folder** is a folder with a path value of `nil`, a name value of
"Files" and an empty children list.


## Track

A **track** is a leaf node of the music library that corresponds to a music
file. A track exposes these properties:

    - **track name** is the localized display name of the music file with the
      extension removed
    - **album name** is the localized display name of the parent folder or "(no
      album)" if the track is a child of the root folder
    - **artist name** is the localized display name of the grandparent folder or
      "(no artist)" if the track is a child or grandchild of the root folder
    - **path** is the absolute path to the music file


## Queue

The **queue** is an in-memory list of tracks to play. The queue has one
property: **tracks** is the list of tracks in the queue, in play order. The same
track may appear in the queue more than once. The queue is owned by the player.

The queue is an **empty queue** when the tracks list is empty.

When given the **add track** command, the queue shall append the given track to
its tracks.

When given the **add folder** command, the queue shall append the track
descendants of the given folder to its tracks in preorder.

When given the **clear** command, the queue shall remove all tracks from its
tracks.


## Player

The **player** is the coordinator of track playback. The player owns the queue.

A **time index** is a non-negative number of seconds, including fractional
seconds, measured from the start of the current track. A time index beyond the
end of the current track is invalid and is clamped to the end of the track.

The player shall have an **audio** property that is the audio wrapper.

The player shall have a **now playing** property that is the now playing
wrapper.

The player shall have a **queue** property that is its queue.

The player shall have a **current track** read-only calculated property that
returns the first track in the queue, or `nil` when the queue is empty.

The player shall have a **next track** read-only calculated property that
returns the second track in the queue, or `nil` when the queue contains fewer
than two tracks; the next track is passed to the audio wrapper to support
gapless playback.

The player shall have a **time index** property that is the time index for the
current track, or zero when the current track is `nil`.

The player shall have an **is playing** read-only boolean property that returns
true when the player is in the playback state and false when in the stopped
state. The "is playing" property may be implemented as a variable or as a
calculated property read from the audio wrapper.

**Playback** is the player state where audio is being played.

**Stopped** is the player state where no audio is being played. The player does
not have a separate "paused" state: the current track and time index properties
control where playback starts or resumes.


### Playback

While in playback and while there is a next track, when it finishes playing the
current track, the audio wrapper shall begin playing the next track without a
gap.

While in playback and while there is no next track, when it finishes playing the
current track, the audio wrapper shall stop playback.

While in playback, when the audio wrapper finishes playing the current track,
the player shall remove it from the queue.

While in playback, the player shall keep the time index in sync with the audio
wrapper by callback, notification or polling.

While in playback, when the system pauses audio, the player shall update the
time index to the current playback position, stop audio playback and enter the
stopped state.

While stopped, when the system resumes audio and while there is a current track,
the player shall start playing the current track at the time index and enter the
playback state.

### Play command

While in playback, if given the **play** command, the player shall ignore the
command.

While stopped and while there is a current track, when given the play command,
the player shall start playing the current track at the time index and enter the
playback state.


### Stop command

While stopped, if given the **stop** command, the player shall ignore the
command.

While in playback, when given the stop command, the player shall update the time
index to the current playback position, stop audio playback and enter the
stopped state.


### Back command

While the queue is not empty, when given the back command, the player shall set
the time index to zero.

While in playback, when given the back command, the player shall begin playing
the current track from the start.


### Next command

While the queue is not empty, when given the next command, the player shall set
the time index to zero and discard the current track.

While in playback and while there is a next track, when given the next command,
the player shall stop playing the current track and begin playing the next track
from the start.

While in playback and while there is no next track, when given the next command,
the player shall stop playing the current track and enter the stopped state.


### Clear command

While the queue is not empty, when given the clear command, the player shall set
the time index to zero and clear the queue.

While in playback, when given the clear command, the player shall stop playback
and enter the stopped state.


### Command availability

While the queue is empty, the player shall ignore the play, stop, back, next and
clear commands.


### Now playing

While the queue is not empty, when the current track changes, when the player
enters the playback or stopped state, and when the player is given the back
command, the player shall give the now playing wrapper the show command with the
track name, album name and artist name of the current track, its duration, the
time index and whether the player is in playback.

When the queue becomes empty, the player shall give the now playing wrapper the
clear command.

The player shall take the duration of the current track from the audio wrapper
while in playback, show a duration of zero until the audio wrapper reports one,
and keep the reported duration until the current track changes.

While in playback, when the audio wrapper first reports the duration of the
current track, the player shall give the now playing wrapper the show command.

While in playback, the player shall not give the now playing wrapper the show
command only because the time index advanced.

When the now playing wrapper reports the play, stop, back or next command, the
player shall act as if given that command.


# Snapshots

The snapshot library shall export two functions: take snapshot and remove
snapshot.

The snapshot library functions shall take a file system wrapper object as a
parameter.

The **working directory** is a directory supplied by the caller in which the
snapshot library and the file-sharing library place their files.

The snapshot library functions shall take the working directory as a parameter.

The snapshot library functions shall place the snapshot in a subdirectory of the
working directory and shall not remove the working directory itself.

The **take snapshot** function shall remove any previous snapshot, take a new
snapshot of the music root directory and return the location of the snapshot.

If it cannot create the snapshot, the take snapshot function shall return an
error.

The **remove snapshot** function shall remove the snapshot.

If it cannot remove the snapshot, the remove snapshot function shall return an
error.


# CSV

The CSV library shall export two functions: parse CSV and generate CSV.

The CSV library shall implement CSV parsing and generation in accordance with
[RFC 4180](https://datatracker.ietf.org/doc/html/rfc4180) with modifications as
noted here.

The **parse CSV** function shall take a CSV file as text data encoded in UTF-8
and return an array of arrays of strings where each array of strings represents
one record in the CSV.

The parse CSV function shall accept carriage return (CR), line feed (LF) or a
CRLF pair as the end of record marker.

If parsing fails, the parse CSV function shall return `nil` and an error
describing the failure.

If a subsequent record does match the field count of the first record, the parse
CSV function shall fail and return an error.

The **generate CSV** function shall take an array of array of strings and
return a CSV file as text data encoded in UTF-8 where each array of strings
represents a record.

The generate CSV function shall only quote fields where necessary.

The generate CSV function shall use CRLF as the end of record marker.


# Tarball

The tarball library shall use `libarchive` for creating and parsing in-memory
tar files.

The tarball library shall define the **tarball entry** class with these
read-only properties:, **relative path**; **size** in bytes; **mtime**, a
`time_t` value.

The tarball library shall define the **tarball writer** class that generates a
tar file incrementally in memory.

A tarball writer shall generate tar files in the GNU tar format, which stores
paths of any length as uninterpreted bytes.

A tarball writer shall have these read-only property: **base directory**, the
absolute path to the directory where files will be found; **entries**, an array
of tarball entry objects to go in the tar file; **file system**, a file system
wrapper object.

A tarball writer shall have a calculated read-only property **tarball size**,
which is the calculated size of the resulting tar file.

A tarball writer shall be initialized with an array of tarball entries.

A tarball writer shall be used once to generate a tar file, then discarded.

A tarball writer shall have one method, **next buffer** which shall return a
buffer an `NSData` object containing the next chunk of the tar file on success
or `nil` and an error on failure.

The next buffer method shall generate an in-memory tar file containing files
corresponding to and in the same order as the entries array.

The next buffer method shall use private instance variables on the tarball
writer object as necessary to maintain state between calls.

The next buffer method shall return up to 64 KB of data at a time.

The next buffer method shall return `nil` and an error when called after the
complete tar file has been generated.

The next buffer method shall use the relative path property of each tarball
entry as the source of the filename and path for each entry in the tar file; the
base directory is only used to locate files.

The next buffer method shall store filenames and paths as UTF-8 encoded bytes in
the default normal form returned by the tarball entry.

The next buffer method shall use the size and mtime properties of each tarball
entry as the source of these values for the corresponding tar file entry header.

The next buffer method shall set the owner and group information for each entry
in the tar file to zero or empty values.

The next buffer method shall set the file mode for each entry in the tar file to
`0666` so it is readable and writable by everyone.

The next buffer method shall use a file reader obtained from the file system
wrapper and a 1 MB buffer for reading file data.


# File transfer

The file transfer module shall contain code shared between the file sharing and
file syncing modules.


## Track metadata

The **track relative path** is the track path relative to the root folder of a
given music library, where the music library may be loaded from the music root
directory or the snapshot inside the working directory.

A **track metadata** holds the facts about a track's music file that are
gathered by reading the file. A track metadata has these properties:

    - **relative path** is the track relative path of the track the metadata
      describes
    - **size** is the music file size in bytes, as given by `stat.st_size` or
      equivalent library call
    - **file hash** is the XXH3 64-bit hash of the contents of the music file,
      or zero if the hash could not be calculated

MC Mus shall have a **load track metadata** function that is called with a list
of tracks and the root directory of the music library the tracks were loaded
from, and returns a list of track metadata, in the order of the given tracks,
along with the list of errors encountered, which is empty when loading succeeded
completely.

If it cannot read the size of a track's music file, the load track metadata
function shall add the error to the list of errors, omit that track from the
returned track metadata and continue with the next track.

If it cannot calculate the hash of a track's music file, the load track metadata
function shall add the error to the list of errors and return track metadata for
that track with a file hash of zero.


## Manifest

The **manifest** data structure is an in-memory data structure with fast key
lookup where keys are track relative paths and values are the corresponding
track metadata.

The **manifest CSV** file shall contain a header record and one record for each
track in the manifest sorted by the path field. An example manifest CSV is
below.

```csv
path,size,hash
<artist1>/<album1>/<track1.mp3>,12345,1311768467463790320
<artist1>/<album1>/<track2.m4a>,23456,81985529216486895
```

The manifest CSV file shall include a header record with fields "path", "size"
and "hash".

The manifest CSV file shall put track relative path of the track in the path
field.

The manifest CSV file shall put the size of the track, in bytes, in the size
field as a decimal integer.

The manifest CSV file shall put the file hash digest of the track, calculated
using the XXH3 64-bit hash algorithm, in the hash field as a decimal integer;
the file hash digest shall be stored in the XXH3 hash preferred digest integer
format, which is big endian.

The manifest data structure shall have an initializer that accepts an array of
track metadata objects.

The manifest data structure shall have an initializer that accepts a manifest
CSV stored in a data object.

The manifest data structure shall have an "add or replace track" method that
takes a track metadata object and replaces an existing object with the same
track relative path or adds it if no object has the same track relative path.

The manifest data structure shall have an "add or replace tracks from array"
method that takes an array of track metadata objects and has the same effect as
calling the "add or replace track" method on each item in the array sequentially.

The manifest data structure shall have a "tracks missing from" method that
accepts another manifest data structure as the "missing from" parameter and
returns the array of track metadata objects that are pressent in the method's
target manifest data structure but missing from the "mising from" parameter
manifest data structure.

The manifest data structure shall have a "tracks changed in" method that accepts
another manifest data structure as the "changed in" parameter and returns the
array of track metadata objects that have the same track relative path values in
both manifests but different file hash values.


# File sharing

The file sharing module shall consist of the file sharing object and supporting
code.

The **file sharing object** shall define the high level interface between the
app and code running on the file sharing thread.

The file sharing object shall run on the app's main thread.

The file sharing object shall have an initializer that takes the music root
directory and the working directory and returns a file sharing object in the off
state.

If it has no music root directory or no working directory when started, the file
sharing object shall report an error and remain off.

While sharing, the file sharing object shall expose the port the file sharing
server is listening on.

The **file sharing thread** shall manage the background thread and run loop
where file sharing operations run.

When started, the file sharing thread shall take a snapshot of the music
directory inside the working directory, load tracks and track metadata from the
snapshot, build the manifest, write the manifest CSV to the working directory
and start the file sharing server.

Immediately after the snapshot completes, the file sharing thread shall record
the current time from the clock wrapper as the **snapshot time**, a `time_t`
value, and give it to the file sharing server.

The manifest CSV file shall be saved to the file sharing working directory with
the filename `manifest.csv`.

If a previous manifest CSV exists in the file sharing working directory, the
file sharing thread shall overwrite it.

When stopped, the file sharing thread shall stop the file sharing server, remove
the manifest CSV and remove the snapshot.


## File sharing server

TODO: define security requirements in a future revision.

The **file sharing server** shall use the HTTP 1.1 protocol without TLS.

The file sharing server shall select an available port to listen on, and
advertise that port via Bonjour.

The file sharing server shall use the `CFHTTPMessageRef` struct and associated
functions from Apple's Core Foundation library to implement HTTP message
parsing.

The file sharing server shall allow only one client at a time to make requests.

The file sharing server shall allow up to six simultaneous connections from the
same client.

If the same client opens a seventh simultaneous connection, the file sharing
server shall respond to any request on this connection with status "429 Too Many
Requests" and close the connection.

The **idle time** for a connection is the time from connection accept to reading
the first bytes of a request, or the time from writing the last byte of a
response to reading the first bytes of the next request.

The file sharing server shall track the idle time for each connection, setting
it to zero when the first bytes of a request are received.

If the idle time for a connection exceeds ten seconds, the file sharing server
shall close that connection.

The **request read time** for a connection is the time from reading the first
bytes of a request to reading the last bytes of a request.

The file sharing server shall track the request read time for each connection,
setting it to zero when the last bytes of a request are received.

If the request read time for a connection exceeds ten seconds, the file sharing
server shall consider the request failed and close the connection.

When it starts, the file sharing server shall be in the "waiting for client"
state.

When it enters the "waiting for client" state, including when it starts, the
file sharing server shall notify the file sharing object that it is in the
"waiting for client" state.

When it completely reads the first request from a client, the file sharing
server shall enter the "client connected" state.

The file sharing server shall use the IP address of the client connection to
distinguish one client from another.

The file sharing server shall use the value of the `User-Agent` header as the
client device name.

If the request is missing the `User-Agent` header, the file sharing server shall
return a response with status code "400 Bad Request" and the plain text response
body "Missing User-Agent header" and close the connection.

If it is unable to parse the request, the file sharing server shall return a
response with status code "400 Bad Request" and the plain text response body
"Invalid request" and close the connection.

When it enters the "client connected" state, the file sharing server shall
notify the file sharing object that it is in the "client connected" state,
sending the client device name as part of the notification.

While in the "client connected" state, if it receives a request from a different
client, the file sharing server shall return a response with status code "503
Service Unavailable" and the plain text response body "Max clients connected"
and close the connection.

While in the "client connected" state, the file sharing server shall keep a
count of active requests.

When it begins reading a request from the client, the file sharing server shall
increment the active request count.

When it has sent the last data for a response, the file sharing server shall
decrement the active request count.

If it closes a connection with an active request, the file sharing server shall
decrement the active request count.

While in the "client connected" state, when it decrements the active request
count to zero, the file sharing server shall enter the "client lingering" state
and start the five second "client timeout" timer.

While in the "client lingering" state, when it increments the active request
count from zero to 1, the file sharing server shall cancel the "client timeout"
timer and enter the "client connected" state.

While in the "client lingering" state, when the "client timeout" timer expires,
the file sharing server shall enter the "waiting for client" state.


### Get manifest

The file sharing server shall accept GET `/manifest` and respond with status
"200 OK", header `Content-Type: text/csv;charset=UTF-8`, a `Content-Length`
header equal to the size of the manifest CSV file and with a body containing the
manifest CSV file.


### Post files

A **tarball CSV** shall contain a header record and one record for each track
being requested. An example tarball CSV is below.

```csv
path
<artist1>/<album1>/<track1.mp3>
<artist1>/<album1>/<track2.m4a>
```

A tarball CSV file shall include a header record with field "path".

A tarball CSV file shall contain track relative paths in the path field.

The file sharing server shall accept POST `/files` containing a tarball CSV in
the request body.

If it receives a request for `/files` with a method other than POST, the file
sharing server shall respond with status "405 Method Not Allowed".

If the `Content-Length` header is missing or is zero, the file sharing server
shall respond to POST `/files` with status "400 Bad Request" and the plain text
response body "Invalid content length".

The file sharing server shall read exactly `Content-Length` bytes as the POST
`/files` request body: when fewer bytes arrive, the request read time limit
applies; bytes that follow the body are read as the next request.

If the `Content-Type` header is missing or does not have the value
`text/csv;charset=UTF-8`, the file sharing server shall return "400 Bad Request"
and the plain text response body "Invalid content type".

If the tarball CSV in the POST `/files` request body cannot be parsed, is empty,
does not begin with a header record whose only field is "path" or contains no
records other than the header, the file sharing server shall respond with status
"400 Bad Request" and the plain text response body "Invalid CSV".

When it parses the tarball CSV, the file sharing server shall calculate the
requested size by summing the size field obtained by looking up the track
relative path in the manifest.

If the tarball contains a track relative path not in the manifest, the file
sharing server shall respond to POST `/files` with status "400 Bad Request" and
the plain text response body "Unknown track".

If the requested size is greater than 100 MB (100 × 1024 × 1024 bytes) and the
count of requested track files is more than one, the file sharing server shall
respond to POST `/files` with status "400 Bad Request" and the plain text
response body "Tarball too big".

If it cannot calculate the size of the generated tarball, the file sharing
server shall respond to POST `/files` with status "500 Internal Server Error"
and the plain text response body "Tarball failed".

When the tarball CSV is valid, the file sharing server shall respond with status
"200 OK", `Content-Type: application/x-tar`, `Content-Length` equal to the
generated tarball size and a response body containing the generated tarball of
the requested track files from the snapshot music library in the order given in
the tarball CSV.

The file sharing server shall use the snapshot time as the mtime of every
tarball entry in the generated tarball.

The generated tarball shall be uncompressed and shall be generated incrementally
in memory and written directly to the file sharing server connection socket.

If generating the tarball fails after the response has begun, the file sharing
server shall close the connection.


## Bonjour

The file sharing server shall advertise itself via Bonjour using the service
name `_mcmus._tcp`.


## Test server

**Share test** is a stand-alone command line tool for macOS only that creates a
file sharing object which runs the file sharing thread and server for testing.

Share test shall link to the file-sharing and wrappers libraries.

Share test shall accept one required positional command line arguments:
`MUSIC_DIR` specifies the location of the music root directory.

If the `MUSIC_DIR` command line argument is missing, share test shall exit with
an error and a usage message.

If the `MUSIC_DIR` command line argument is a relative path, share test shall
resolve it against the current working directory.

If the music root directory is missing or unreadable, share test shall exit with
an error.

Share test shall accept the command line option: `--workdir=DIR`, where the
`DIR` value is required, specifies the working directory where the snapshot and
manifest are written.

If the `DIR` value of the `--workdir` option is a relative path, share test
shall resolve it against the current working directory.

When the `--workdir=DIR` option is not given, share test shall use the current
working directory as the working directory.

If the working directory is missing or unreadable, share test shall exit with an
error.

Share test shall write status messages to `stdout` and errors to `stderr`, using
the same text for status messages that the app uses where practical.

Share test shall write each status message to a separate line.

Share test shall write a status message with the port it is listening on at
startup.

Share test shall write a status message with the Bonjour share name once the
file sharing server is advertised.

Share test shall shut down gracefully when it receives `SIGINT` by calling the
appropriate stop method of the file sharing object and waiting for it to
complete before exiting with status 0.


## Test client

**Sync test** is a stand-alone command line tool for macOS only that creates a
file syncing object for testing.

Sync test shall link to the file-syncing and wrappers libraries.

Sync test shall accept one required positional command line arguments:
`MUSIC_DIR` specifies the location of the music root directory.

If the `MUSIC_DIR` command line argument is missing, sync test shall exit with
an error and a usage message.

If the `MUSIC_DIR` command line argument is a relative path, sync test shall
resolve it against the current working directory.

If the music root directory is missing or unreadable, sync test shall exit with
an error.

Sync test shall accept the command line option: `--workdir=DIR`, where the `DIR`
value is required, specifies the working directory.

If the `DIR` value of the `--workdir` option is a relative path, sync test shall
resolve it against the current working directory.

When the `--workdir=DIR` option is not given, sync test shall use the current
working directory as the working directory.

If the working directory is missing or unreadable, sync test shall exit with an
error.

Sync test shall accept the command line option: `--manifest=MANIFEST_PATH`,
where the `MANIFEST_PATH` value is required, specifies the manifest CSV file
path.

If the `MANIFEST_PATH` value of the `--manifest` option is a relative path, sync
test shall resolve it against the current working directory.

When the `--manifest=MANIFEST_PATH` option is not given, sync test shall use
`manifest.csv` in the working directory as the manifest CSV file path.

When it starts, sync test shall ask the file syncing object to find file shares,
with room for 8 file shares and a timeout of 5 seconds.

If finding file shares fails, sync test shall write the error code to `stderr`
and exit with a non-zero status.

When finding file shares succeeds, sync test shall write each file share found
to `stdout` on a separate line, or the message "No file sharing servers found."
if there are none, and exit with status 0.

When a file share resolves to a URL, sync test shall ask the file syncing object
to get the manifest from the server at that URL.

When getting the manifest succeeds, sync test shall write the number of tracks
in the server manifest to `stdout` and exit with status 0.

If getting the manifest fails, sync test shall write the error domain and code
to `stderr` and exit with a non-zero status.


## Create manifest tool

**Create manifest** is a stand-alone command line tool for macOS only that
writes the manifest for a music root directory without running the file sharing
server.

Create manifest shall link to the file-transfer and wrappers libraries.

Create manifest shall accept one required positional command line arguments:
`MUSIC_DIR` specifies the location of the music root directory.

If the `MUSIC_DIR` command line argument is missing, create manifest shall exit
with an error and a usage message.

If the `MUSIC_DIR` command line argument is a relative path, create manifest
shall resolve it against the current working directory.

If the music root directory is missing or unreadable, create manifest shall exit
with an error.

Create manifest shall accept the command line option: `--workdir=DIR`, where the
`DIR` value is required, specifies the working directory where the manifest is
written.

If the `DIR` value of the `--workdir` option is a relative path, create manifest
shall resolve it against the current working directory.

When the `--workdir=DIR` option is not given, create manifest shall use the
current working directory as the working directory.

If the working directory is missing or unreadable, create manifest shall exit
with an error.

Create manifest shall load the music library from the music root directory and
load track metadata for its tracks.

While loading track metadata, create manifest shall write progress messages to
`stdout` giving the number of tracks loaded and the total number of tracks,
ending with a message for the total.

When `stdout` is a terminal, each progress message shall overwrite the previous
one; otherwise create manifest shall write each progress message to a separate
line.

If loading the music library or loading track metadata reports errors, create
manifest shall write each error to `stderr` and continue.

When loading track metadata is done, create manifest shall create a manifest
from the track metadata and write it to `manifest.csv` in the working directory,
overwriting any previous manifest.

When writing the manifest succeeds, create manifest shall write the number of
tracks in the manifest and the manifest path to `stdout` and exit with status 0.

If writing the manifest fails, create manifest shall write the error to `stderr`
and exit with a non-zero status.


## Test scripts


### Get manifest

The `get-manifest` test script shall be written in Python, shall be executable
and shall use `/usr/bin/env -S uv run --script` in its shebang line.

The `get-manifest` test script shall require Python 3.9 or later.

The `get-manifest` test script shall use the
[`zeroconf`](https://pypi.org/project/zeroconf/) package for Bonjour support

The `get-manifest` test script shall specify dependencies using [inline script
metadata](https://packaging.python.org/en/latest/specifications/inline-script-metadata/).

The `get-manifest` test script shall use Python type annotations.

The `get-manifest` test script shall be located in the project `scripts/`
directory.

The `get-manifest` test script shall locate and connect to the file sharing
server, send a `GET /manifest` HTTP request, write the returned manifest to
`stdout`, and disconnect.

If it encounters an error, the `get-manifest` test script shall write an error
message to `stderr`.


### Full sync

The `full-sync` test script shall be written in Python, shall be executable
and shall use `/usr/bin/env -S uv run --script` in its shebang line.

The `full-sync` test script shall require Python 3.9 or later.

The `full-sync` test script shall use the
[`zeroconf`](https://pypi.org/project/zeroconf/) package for Bonjour support

The `full-sync` test script shall specify dependencies using [inline script
metadata](https://packaging.python.org/en/latest/specifications/inline-script-metadata/).

The `full-sync` test script shall use Python type annotations.

The `full-sync` test script shall be located in the project `scripts/`
directory.

The `full-sync` test script shall fail by writing error messages to `stderr` and
exiting with a non-zero status.

The `full-sync` test script shall format elapsed time values in seconds rounded
to the nearest tenth of a second and format rounded values below one tenth of a
second as zero.

The `full-sync` test script shall require one positional command line argument:
`WORKDIR`, the working directory.

The `full-sync` test script shall have command line options `--extract` and
`--help`.

If there is an error parsing command line arguments, the `full-sync` test script
shall write a usage message to `stderr` and fail.

When the `--help` command line option is given, the `full-sync` test script
shall write a usage message to `stdout` and exit with status zero.

If the working directory is missing or not accessible, the `full-sync` test
script shall fail.

When it starts, the `full-sync` test script shall locate and connect to the file
sharing server, send a `GET /manifest` HTTP request and parse the returned
manifest CSV into an in-memory data structure and write the manifest CSV to the
working directory.

If it cannot locate the file sharing server, the `full-sync` test script shall
fail.

If it encounters an error with the `GET /manifest` HTTP request, the `full-sync`
test script shall fail.

If it cannot parse or write the manifest CSV, the `full-sync` test script shall
fail.

When it has received the manifest CSV, the `full-sync` test script shall divide
manifest records into two groups: **large tracks** are tracks equal to or larger
than 100 MB; **small tracks** are tracks smaller than 100 MB.

The `full-sync` test script shall generate one tarball CSV for each large track.

The `full-sync` test script shall sort the manifest records of small tracks by
the path field, segment this ordered list into groups smaller than 100 MB and
generate one tarball CSV for each group.

When it has generated the tarball CSVs, the `full-sync` test script shall write
each one to the working directory with names `tarball-001.csv`,
`tarball-002.csv`, etc.

When it has written the tarball CSVs to the working directory, the `full-sync`
test script shall sequentially make a POST `/files` request to the file sharing
server for each tarball CSV.

When it begins receiving the response body for the POST `/files` request, the
`full-sync` test script shall write the response body to the working directory
with names `tarball-001.tar`, `tarball-002.tar`, etc, matching the corresponding
tarball CSV name for the request.

The `full-sync` test script shall time each POST `/files` request and write the
elapsed time to `stdout` when the complete response is received, with a message
in the format "Received tarball-001.tar in 0.8 seconds", where "tarball-001.tar"
is the corresponding CSV and tar file name and "0.8" is the elapsed time.

When the `--extract` command line option is given, the `full-sync` test script
shall create the subdirectory `music/` in the working directory.

When the tar file has been received and the `--extract` command line option has
been given, the `full-sync` test script shall extract the tar file into the
`music/` subdirectory in the working directory.

When the `full-sync` test script exits, it shall write the script running time
to `stdout` with a message in the format "Full sync completed in 5.1 seconds",
where "5.1" is the script running time.

If the POST `/files` request fails, the `full-sync` test script shall write an
error to `stderr`, continue with the next tarball CSV (if any) and set the
script exit status to non-zero.

When all POST `/files` request have completed and optionally all tar files
extracted, the `full-sync` shall exit with a zero status if no POST `/files`
request failed or non-zero otherwise.


# File syncing

The file syncing module shall consist of the file share finder, the file syncing
object and supporting code.

The **file share finder** is an object that locates file sharing services with
the service name `_mcmus._tcp` on the local network using Bonjour.

A **file share** is an object that holds the service information returned by
Bonjour.


## File share finder

The file share finder shall accept a timeout in seconds at initialization.

The file share finder shall use a delegate interface to inform the caller of
success or failure events.

The file share finder delegate interface shall define delegate methods "did find
file shares" and "did fail to browse with error".

The file share finder shall accept a delegate and a delegate queue at
initialization.

The file share finder shall call all delegate methods asynchronously on the
delegate queue.

The file share finder shall accept a serial queue at initialization.

The file share finder shall do all processing except for delegate methods on the
serial queue.

The file share finder shall accept a DNS wrapper at initialization.

The DNS wrapper shall wrap all DNS service functions required for Bonjour
browsing.

The file share finder shall accept a clock wrapper at initialization.

The clock wrapper shall wrap all timer functions required to implement an
asynchronous timeout while browsing for Bonjour services.

The file share finder shall have a public "start" method.

When the start method is called, the file share finder shall set a timer for the
given timeout value and begin browsing for file sharing services.

When the timer expires, the file share finder shall return any file shares that
it found by calling the "did find file shares" delegate method.

If it encounters an error after finding one or more file shares, the file share
finder shall ignore the error and return the file shares by calling the "did
find file shares" delegate method.

If it encounters an error before finding any file shares, the file share finder
shall return the error by calling the "did fail to browse with error" delegate
method.

When it has called one of the delegate methods, the file share finder shall stop
Bonjour browsing and clean up resources.


## File syncing object

The **file syncing object** shall define the high level interface between the
app and background file syncing operations.

The **local manifest** is a manifest that represents the state of the client
music library.

The **server manifest** is a manifest created from the manifest CSV returned by
the file sharing server.

The file syncing object shall have an initializer that takes these parameters at initialization:

    - music root directory
    - working directory
    - manifest CSV file path
    - client name

When it is initialized, the file syncing object shall read the local manifest
from the manifest CSV file path if that file exists and is readable, otherwise
it shall create a new empty local manifest.

The file syncing object shall accept a file system wrapper at initialization.

The file syncing object shall use the file system wrapper to read and write the
local manifest CSV file.

The file syncing object shall use a delegate interface to inform the caller of
success, progress and failure events.

The file syncing delegate interface shall define methods "did resolve file share
to url", "did get manifest", "will sync tracks", "did sync subtotal of total
tracks", "did sync tracks" and "did fail with error".

The file syncing object shall accept a delegate and a delegate queue at
initialization.

The file syncing object shall call all delegate methods asynchronously on the
delegate queue.

The file syncing object shall accept a serial queue at initialization.

The file syncing object shall do all processing except for delegate methods on
the serial queue.

The file syncing object shall have a public "sync with file share" method.

When the "sync with file share" method is called, the file syncing object shall
perform the following operations asynchronously on the serial queue in order:

    - resolve the file share
    - get the server manifest
    - calculate removed, changed and added tracks lists
    - remove local tracks not present on the server
    - group changed and added tracks into tarball lists
    - download a tar file for each tarball list from the server
    - unarchive each tar file into the music root directory


### Resolve the file share

The file syncing object shall use Bonjour to resolve the file share into a URL.

The file syncing object shall accept a DNS wrapper at initialization.

The DNS wrapper shall wrap all DNS service functions required for Bonjour
resolution.

The file share finder shall accept a clock wrapper at initialization.

The clock wrapper shall wrap all timer functions required to implement an
asynchronous timeout while resolving Bonjour services.

When Bonjour resolution completes, the file syncing object shall return the
resolved server URL by calling the "did resolve file share to url" delegate
method and then get the server manfest.

If Bonjour resolution takes longer than 3 seconds, the file syncing object shall
return a timeout error by calling the "did fail with error" delegate method and
stop syncing.

If it encounters an error in Bonjour resolution, the file syncing object shall
return the error by calling the "did fail with error" delegate method and stop
syncing.

When it has called one of the delegate methods, the file syncing object shall
cancel any outstanding timers and clean up resources.


### Get the server manifest

TODO: URL session wrapper

The file syncing object shall make an HTTP GET `/manifest` request to the file
sharing server to get the server manifest as a manifest CSV file.

When it receives and parses the server manifest, the file syncing object shall
return the server manfest by calling the "did get manifest" delegate method and
then calculate the tracks lists.

If the HTTP GET `/manifest` request fails, the file syncing object shall return
the error by calling the "did fail with error" delegate method and stop syncing.

If parsing the server manifest CSV fails, the file syncing object shall shall
return the error by calling the "did fail with error" delegate method and stop
syncing.


### Calculate tracks lists

The **removed tracks list** is an array of track metadata objects for tracks
that are present in the local manifest when syncing starts but missing from the
server manifest.

The **added tracks list** is an array of track metadata objects for tracks that
are present in the server manifest but missing from the local manifest.

The **changed tracks list** is an array of track metadata objects for tracks
that are present in both the local manifest and the server manifest but have
different file hashes.

The **modified tracks total** is the sum of the count of tracks in the removed
tracks list, the added tracks list and the changed tracks list.

The file syncing object shall calculate the removed tracks list, added tracks
list and changed tracks list using the local manifest and server manifest.

When it has calculated the three tracks lists, the file syncing object shall
calculate the modified tracks total.

When the modified tracks total is zero, the file syncing object shall call the
"did sync tracks" delegate method with the modified tracks total as an argument
and stop syncing.

When the modified tracks total is greater than zero, the file syncing object
shall call the "will sync tracks" delegate method with the modified tracks total
as an argument.

When it has called the "will sync tracks" delegate method, the file syncing
object shall remove local tracks.


### Remove local tracks

The **modified tracks subtotal** is the count of tracks that have been deleted
from the local music library or have been downloaded from the server so far.

When local track removal starts, the file syncing object shall initialize the
modified tracks subtotal to zero.

The file syncing object shall delete each removed track from the music library.

The file syncing object shall use the file system wrapper to delete removed
track files.

When it has deleted a removed track file, the file syncing object shall also
remove the corresponding track metadata from the local manifest.

If deletion of a removed track fails, the file syncing object shall log the
error, leave the corresponding track metadata in the local manifest and
continue.

When it has completed track removal, including when the removed tracks list is
empty, the file syncing object shall write the local manifest to the local
manifest CSV path.

When it has completed track removal, the file syncing object shall add the count
of the removed track list (irregardless of any deletion failures) to the
modified tracks subtotal.

When it has written the local manifest to disk, the file syncing object shall
call the "did sync subtotal of total tracks" delegate method with the modified
tracks subtotal and the modified tracks total as arguments.

When it has written the local manifest to disk, the file syncing object shall
group tracks into tarball lists.


### Group tracks into tarball lists

A **tarball list** is an array of track metadata objects that either: contains
one track metadata object with a size equal to or exceeding 100 MB; or contains
one or more track metadata objects with sizes adding up to less than 100 MB.

The **download tracks lists** is an array of track metadata objects formed by
joining the added tracks list and changed tracks list then sorting the array by
the relative path property.

The **tarball ID** is a sequential integer value starting at one.

The file syncing object shall create tarball lists by segmenting the download
tracks list in order into tarball lists.

The file syncing object shall assign a tarball ID to each tarball list.

The file syncing object shall store the tarball lists in a dictionary with the
tarball ID as the key and the tarball list as the value.

When it has created the tarball lists, the file syncing object shall download
the tar files corresponding to the tarball lists.


### Download tar files

The file syncing object shall make an HTTP POST `/files` request to the file
sharing server for each tarball list.

The file syncing object shall convert each tarball list to a tarball CSV and
send the tarball CSV as the POST `/files` request body.

The file syncing object shall run each POST `/files` request on the serial
queue.

The file syncing object shall associate the tarball ID of each tarball list with
the corresponding POST `/files` request.

The file syncing object shall run each POST `/files` request with a default URL
session configuration that allows up to six simultaneous connections to the file
sharing server.

The file syncing object shall have at most five POST `/files` requests in
progress at a time, since the timeout of a request runs while the request waits
for a connection.

The file syncing object shall start POST `/files` requests in order of tarball
ID.

When a POST `/files` request completes, whether or not it succeeds, the file
syncing object shall start the request for the next tarball list that has not
been requested.

The file syncing object shall handle each response asynchronously by
unarchiving the returned tar file.


### Unarchive each tar file

When a HTTP POST `/files` request completes with status code "200 OK", the file
syncing object shall find the tarball ID associated with the request.

If the associated tarball ID is missing, the file syncing object shall log the
error and stop processing the response.

If the associated tarball ID does not match an existing tarball list, the file
syncing object shall log the error and stop processing the response.

The file syncing object shall retrieve the tarball list corresponding to the
tarball ID.

If the HTTP response does not have status code "200 OK", the file syncing object
shall stop processing the response.

When a HTTP POST `/files` request completes with status code "200 OK", the file
syncing object shall extract the returned tar file into the music root directory.

The file syncing object shall update the local manifest with the track metadata
for each extracted file in the returned tar file.

If it encounters an error extracting a track file from the returned tar file,
the file syncing object shall stop extraction, leaving the local manifest
unchanged for the unextracted track files.

When it has finished extraction, the file syncing object shall write the local
manifest to the local manifest CSV path.

When it has finished extraction, the file syncing object shall add the count of
the tarball list (irregardless of any extraction failures) to the modified
tracks subtotal.

When it has finished extraction, the file syncing object shall call the "did
sync subtotal of total tracks" delegate method with the modified tracks subtotal
and the modified tracks total as arguments.

When it has finished extraction, the file syncing object shall delete the
current tarball list.

When there are no tarball lists remaining, the file syncing object shall call
the "did sync tracks" delegate method with the modified tracks total as the
argument.


# Launch behavior

The **music library store** is the object owned by the app that holds the app
music library and the errors from the most recent load. The music library store
has these properties: **library** is the app music library, initially an empty
music library; **load errors** is the list of errors from the most recent load,
initially empty; **load did fail** is a read-only calculated property that is
true when load errors is not empty.

When the app launches, MC Mus shall create a music library store and share it
with other views.

When the app launches, MC Mus shall create a player with an empty queue and
share the player with other views.

When the app launches and the `--demo` command line option is given, MC Mus is
in **demo mode** and shall wrap the file system wrapper in the demo file system
wrapper, created from the `demo-data.json` file in the app bundle, and the audio
wrapper in the demo audio wrapper, created with the URL of the `demo-track.mp3`
file in the app bundle, before creating the music library store and the player.

On macOS, when the app launches and the `--root` command line option is given
followed by a path, MC Mus shall give the path to the music library store as the
root override, resolving a relative path against the working directory.

On macOS, when both the `--demo` and `--root` command line options are given, MC
Mus shall ignore the `--root` option.

On macOS, when the user changes the music root directory, MC Mus shall discard
the root override for the rest of the session.

When the app launches, MC Mus shall locate the music root directory and call the
load music library function in the background, passing it the path of the music
root directory.

If locating the music root directory fails, MC Mus shall treat the failure as a
load result containing an empty music library and the error.

File sharing is not available in demo mode, since the demo root directory does
not exist on the local file system.

When a background load completes, MC Mus shall apply its load result to the
music library store on the main thread, replacing the library and the load
errors.


# User interface

MC Mus shall use "MC Mus" wherever the app name is displayed: window title, app
icon, menus, etc.

On macOS, MC Mus shall show a main window on launch.

The **main window content area** is the part of the main window below the title
bar; it excludes the title bar and any window border. Main window widths and
heights in this document are content area dimensions.

On macOS, MC Mus shall give the main window content area a width of 900 and a
height of 600 the first time the app launches.

On macOS, MC Mus shall give the main window content area a minimum width of 640
and a minimum height of 480.

On macOS, MC Mus shall retain the previous main window width and height between
subsequent launches.

On macOS, MC Mus shall show two equally-sized panels in the main window: the
files panel on the left side and the queue panel on the right side.

On macOS, MC Mus shall only allow one main window without tabs, and shall quit
the app when the main window is closed.

On iOS, MC Mus shall show a main view on launch.

On iOS, while the screen is in right-side-up portrait orientation, MC Mus shall
show two equally-sized panels in the main view: the files panel shall be on the
top and the queue panel on the bottom.

On iOS, where the device supports upside-down portrait orientation, while the
screen is in upside-down portrait orientation, MC Mus shall show two
equally-sized panels in the main view: the files panel shall be on the top and
the queue panel on the bottom.

On iOS, while the screen is in landscape orientation, MC Mus shall show two
equally-sized panels in the main view: the files panel shall be on the left side
and the queue panel on the right side.

A **panel title area** is the area at the top of a panel that holds the title
text and optionally other controls.

On iOS, MC Mus shall draw panel titles on an opaque secondary system background.


## Files panel

The **sync button** is a button with the label "Sync".

The **empty files view** is a view that shows the title "No music", description
"The music library is empty." and a folder system icon all centered in the view.

On macOS, the files panel shall show the title "Files" (it shall not show the
sync button).

On iOS, while the music library is empty, the files panel shall show the title
"Files" and the sync button with bordered style at the top of the panel.

On iOS, while the music library is not empty, the files panel shall hide the
title "Files" and the sync button at the top of the panel.

The files panel shall get the music library and load did fail state from the
app's music library store.

While the music library is empty, the files panel shall show the empty files
view.

On macOS, while the music library is empty, the files panel shall show the empty
files view filling the space above the share status bar.

While the music library is not empty, the files panel shall hide the empty files
view.

While the music library is empty and load did fail is true, the files panel
shall set the description of the empty files view to "The music library did not
load.".


### Files tree

The **files tree** is a tree view that displays a music library on macOS.

A **folder item** is an item in the files tree that contains a folder and shows
the folder name. A folder item can be expanded to show its children or collapsed
to hide them.

A **track item** is an item in the files tree that contains a track and shows
the track name.

On macOS, while the music library is empty, the files panel shall hide the files
tree.

On macOS, while the music library is not empty, the files panel shall show the
files tree backed by the music library, filling the space above the share status
bar.

On macOS, when the user drags a folder item, the files tree shall start a drag
carrying the folder of the item.

On macOS, when the user drags a track item, the files tree shall start a drag
carrying the track of the item.


### Files table stack

The **files table stack** is a navigation stack that displays the music library
on iOS.

A **folder table** is a table view that shows one row for each folder or track
child of the corresponding folder, sets the title to the name of the folder and
adds a sync button in bordered style to the right side of the navigation bar.

A folder table shall draw itself in the standard "plain" style.

A **folder row** is a folder table row that shows the name of the corresponding
folder and contains a "[+]" button (SF Symbol `plus.square`) and a ">" button
(standard disclosure chevron) on the right side of the row.

When the user taps the "[+]" button on a folder row, MC Mus shall add that
folder to the queue.

When the user taps the ">" button on a folder row, MC Mus shall push a new
folder table backed by that folder onto the files table stack.

A **track row** is a folder table row that shows the track name of the
corresponding track and contains a "(+)" (SF Symbol `plus.circle`) button on the
right side of the row.

On iOS, when the user taps the "(+)" button on a track row, MC Mus shall add
that track to the queue.

On iOS, while the music library is empty, the files panel shall hide the files
table stack.

On iOS, while the music library is not empty, the files panel shall show a files
table stack backed by the music library.

On iOS, the folder table shall draw the navigation bar with the same opaque
background as a panel title, regardless of the folder table's scroll position.

On iOS, when the user taps a folder row, the files table stack shall push a new
folder table onto the navigation stack backed by the folder of the tapped row.


### Share status bar

The **share status bar** is a view that displays file sharing control and state
on macOS.

The **share switch** is a toggle switch control that enables and disables file
sharing on macOS.

The **share status label** shows the current status of file sharing on macOS.

The share status bar shall show the label "File Sharing" on the left side and
the share switch on the right side of the bar.

The share status bar shall show the share status label in the available space
between the "File Sharing" label and the share switch; the share status label
shall use a smaller font and lighter color than the "File Sharing" label.

The share switch shall be off by default.

On macOS, while the music library is empty and file sharing is off, the share
switch shall be disabled.

On macOS, the files panel shall show the share status bar at the bottom of the
files panel, whether or not the music library is empty.

On macOS, while file sharing is off, the share status label shall show the
text "Not sharing."

On macOS, while file sharing is on, the share status label shall show the text
"No device connected."

On macOS, MC Mus shall use the app's application support directory as the
working directory for file sharing.

On macOS, when the share switch is switched on, MC Mus shall create a snapshot
of the music library and log the time needed to create the snapshot.

On macOS, if creating a snapshot fails, MC Mus shall set the share switch state
to off and report the error in the share status label.

On macOS, when the share switch is switched off, MC Mus shall remove the
snapshot of the music library.

On macOS, MC Mus shall create and remove snapshots off the main thread so that
the UI stays responsive.

On macOS, while a snapshot is being created or removed, the share switch shall
be disabled and ignore input.

On macOS, if creating or removing a snapshot takes longer than a short delay,
the share status label shall show the text "Creating snapshot…" or "Removing
snapshot…" and an indeterminate progress indicator shall appear between the
share status label and the share switch; once shown, they shall remain visible
for a minimum duration so that they do not flicker.


### Finding shares view

The **stop and clear alert** is an alert dialog with title "Stop and Clear
Queue", description "Stop playback and clear the queue before syncing?", an "OK"
button and a default "Cancel" button.

The **clear alert** is an alert dialog with title "Clear Queue", description
"Clear the queue before syncing?", an "OK" button and a default "Cancel" button.

The **finding shares view** is a view that shows the title "Finding file
shares", description "Finding file share servers.", a folder system icon all
centered in the view and a small spinning activity indicator to the left of the
title.  The activity indicator shall be sized to the font height of the title.

The **finding shares failed alert** is an alert dialog with title "Sync Error",
description "An error occurred while finding file shares." and a default "OK"
button.

The **no shares found alert** is an alert dialog with title "No File Shares
Found", description "Did not find any computers sharing files." and a default
"OK" button.

The **select file share sheet** is an action sheet with title "File Shares", no
description, one button for each file share, and a default cancel button.

The finding shares view shall include the width of the activity indicator with
the width of the title when centering the title.

While the player is in playback, when the user taps the sync button, the file
panel shall show the stop and clear alert.

When the user taps "OK" on the stop and clear alert, the files panel shall
dismiss the alert, stop playback, clear the queue and begin finding file shares.

When the user taps "Cancel" on the stop and clear alert, the files panel shall
dismiss the alert.

While the player is stopped and the queue is not empty, when the user taps the
sync button, the file panel shall show the clear alert.

When the user taps "OK" on the clear alert, the files panel shall dismiss the
alert, clear the queue and begin finding file shares.

When the user taps "Cancel" on the clear alert, the files panel shall dismiss
the alert.

While the queue is empty, when the user taps the sync button, the files panel
shall begin finding file shares.

The files panel shall use the file share finder interface in the file-syncing
library to find file shares.

The files panel shall give the file share finder a timeout of 3 seconds.

On iOS, in demo mode, the sync button shall be disabled, since the demo root
directory does not exist on the local file system.

While the files panel shows the finding shares view or the syncing view, it
shall show the title "Files" and the sync button at the top of the panel,
whether or not the music library is empty, and the sync button shall be
disabled.

While it is finding file shares, the files panel shall hide the current view
(the files table stack or the empty files view) and show the finding shares
view.

If the file share finder fails with an error, the files panel shall show the
finding shares failed alert.

When the user taps "OK" on the finding shares failed alert, the files panel
shall hide the finding shares view and show the previous view (the files table
stack or the empty files view).

When the file share finder finds no file shares, the files panel shall show the
no shares found alert.

When the user taps "OK" on the no shares found alert, the files panel shall hide
the finding shares view and show the previous view (the files table stack or the
empty files view).

When the file share finder finds one or more file shares, the files panel shall
remove any file share from the returned list that differs from a previous entry
only by interface index.

When the file share finder finds one or more file shares, the files panel shall
show the select file share sheet, using the file share service name as the
display name for each file share in the sheet.

When the user taps the "Cancel" button on the select file share sheet, the files
panel shall hide the finding shares view and show the previous view (the files
table stack or the empty files view).

When the user taps one of the file share buttons on the select file share sheet,
the files panel shall hide the finding shares view and show the syncing view.


### Syncing view

The **sync failed alert** is an alert dialog with title "Sync Error",
description "An error occurred while syncing files." and a default "OK" button.

The **syncing view** is a view that shows the title "Syncing files", description
"Syncing files from <file share>.", a folder system icon all centered in the
view and a small spinning activity indicator to the left of the title. The
activity indicator shall be sized to the font height of the title. The service
name of the selected file share shall replace placeholder "<file share>" in the
description text.

The syncing view shall include the width of the activity indicator with the
width of the title when centering the title.

When the files panel shows the syncing view, it shall begin syncing with the
file share that the user selected on the select file share sheet.

The files panel shall use the file syncing object interface in the file-syncing
library to sync files with the selected file share.

The files panel shall give the file syncing object the music root directory of
the music library store as the music root directory, the app's application
support directory as the working directory, the file `manifest.csv` in the
working directory as the manifest CSV file path and the name of the device as
the client name.

While the file syncing object is syncing files, the files panel shall prevent
the device from sleeping when idle.

When the file syncing object finishes or fails, the files panel shall allow the
device to sleep when idle.

When the file syncing object calls the "did sync subtotal of total tracks"
delegate method, the syncing view shall change the description to "Synced <x>%
of files from <file share>." The percent value "<x>" in the description text is
calculated from the ratio of the modified tracks subtotal to the modified tracks
total, rounded to the nearest whole 1%. The service name of the selected file
share shall replace placeholder "<file share>" in the description text.

When the file syncing object calls the "did sync tracks" delegate method, the
files panel shall reload the music library and display the empty files view if
the reloaded music library is empty or the files table stack if the music
library contains tracks.

If the file syncing object calls the "did fail with error" delegate method, the
files panel shall show the sync failed alert.

When the user taps "OK" on the sync failed alert, the files panel shall reload
the music library and display the empty files view if the reloaded music library
is empty or the files table stack if the music library contains tracks.


## Queue panel

The **clear button** is a button with the label "Clear".

The **empty queue view** is a view that shows title "No tracks", description
"The queue is empty." and a "bullet list" system icon all centered in the view.

The queue panel shall show the title "Queue" and the clear button at the top of
the panel. The title shall be centered; the title and clear button shall be
vertically aligned; the clear button shall be horizontally positioned on the
right side of the panel.

The queue panel shall get its tracks from the player's queue.

The queue panel shall show the player panel at the top of the queue panel.

While the queue is empty, the queue panel shall show the empty queue view, hide
the queue table and disable the clear button.

While the queue is not empty, the queue panel shall hide the empty queue view,
show the queue table and enable the clear button.

On macOS, when a track item from the files tree is dropped on the queue panel,
the queue panel shall give the queue the add track command with the track of the
item.

On macOS, when a folder item from the files tree is dropped on the queue panel,
the queue panel shall give the queue the add folder command with the folder of
the item.

When the user clicks or taps it, the clear button shall send the clear command
to the player.


### Player panel

The **player panel** is a view containing playback controls: back, play/stop and
next buttons.

The **play/stop button** is a button that shows a play triangle (SF Symbol
`play.fill`) while the player is stopped and shows a stop square (SF Symbol
`stop.fill`) while the player is in playback.

The **back button** is a button that shows the backward double triangle (SF
Symbol `backward.fill`).

The **next button** is a button that shows the forward double triangle (SF
Symbol `forward.fill`).

The player panel shall show the play/stop button in the center of the panel,
with the back button aligned to the left side of the play/stop button and the
next button aligned to the right side of the play/stop button. The ASCII
schematic below shows the arrangement of buttons in the view.

    +--------------------------------------------------+
    |             [ << ]  [  >  ]  [ >> ]              |
    +--------------------------------------------------+

The back button and next button shall have the same width.

The play/stop button shall be 20% wider than the back button and next button.

The player panel shall have a fixed height tall enough to show its contents with
standard padding and a width that fills the width of the queue panel.

When the queue is empty, the player panel shall disable the back button,
play/stop button and next button.

When the queue is not empty, the player panel shall enable the back button,
play/stop button and next button.

While the player is in playback, when the user clicks or taps it, the play/stop
button shall send the stop command to the player.

While the player is stopped, when the user clicks or taps it, the play/stop
button shall send the play command to the player.

When the user clicks or taps it, the back button shall send the back command to
the player.

When the user clicks or taps it, the next button shall send the next command to
the player.


### Queue table

The **queue table** is a table view with one queued track row for each track in
the queue, in queue order.

A **queued track row** is a table view row in the queue table.

The queue table shall fill all available space in the queue panel below the
player panel.

The queue table shall show a queued track row for each track in the queue, in
the same order as the queue.

The queue table shall draw itself in the standard "plain" style.

When new tracks are added to the queue, MC Mus shall scroll the queue table to
the end so that the last of the newly added queued track rows are visible.


#### Queued track row

A queued track row shall show the track name, album name and artist name in the
same table cell.

A queued track row shall contain two text lines: upper and lower.

The upper text line of a queued track row shall show the track name.

The lower text line of a queued track row shall show the album name and artist
name in smaller, dimmer text, with the album name on the left and left-justified
and the artist name on the right and right-justified.

The ASCII schematic below shows the arrangement of text in the queued track row.

    +--------------------------------------------------+
    | <track name .................................. > |
    | <album name .............. > < .... artist name> |
    +--------------------------------------------------+
    ^                             ^                    ^
    +------------- 60% -----------+-------- 40% -------+

While the album name and artist name both fit on the lower text line of a queued
track row, each shall occupy the width it needs.

While the album name and artist name do not both fit on the lower text line,
the album name shall occupy up to 60% of the lower text line, inclusive of
padding, and the artist name shall occupy up to 40%.

While the track name, album name or artist name does not fit in the available
space, the queued track row shall use elision to truncate the text.


## Menus

### Standard menus

On macOS, MC Mus shall have a menu bar with these menus, in order: the app
("MC Mus") menu, "File", "Edit" and "Window".

On macOS, the app menu shall contain these items, in order: "About MC Mus",
"Settings…" (⌘,), "Services", "Hide MC Mus" (⌘H), "Hide Others" (⌥⌘H), "Show
All" and "Quit MC Mus" (⌘Q).

On macOS, the "File" menu shall contain the item "Close" (⌘W).

On macOS, the "Edit" menu shall contain these items, in order: "Undo" (⌘Z),
"Redo" (⇧⌘Z), "Cut" (⌘X), "Copy" (⌘C), "Paste" (⌘V), "Delete" and "Select
All" (⌘A).

On macOS, the "Window" menu shall contain these items, in order: "Minimize"
(⌘M), "Zoom" and "Bring All to Front".


### Settings menu

On macOS, MC Mus shall have a "Settings…" menu item under the app ("MC Mus")
menu.

On macOS, when the "Settings…" menu item is selected, MC Mus shall present the
setting dialog.


## Settings dialog

The settings dialog shall display one setting: **Music files**.

The music files setting shall consist of the **music files text box**, the label
"Music Files:", a read-only text box that displays the current value of the
music root directory, and the **choose music files button**, a button with label
"Choose…".

The music files text box shall not accept keyboard focus; the tab order of the
settings dialog shall skip it.

The music files text box shall allow the user to select and copy its text but
shall not allow the user to edit it.

When a user clicks the choose music files button, the settings dialog shall open
the system file chooser, initialized to the current path in the music files text
box, and configured to allow the user to choose a directory and with allowed
content types set to `.mp3` and `.m4a` files so that other file types are
dimmed.

When the user chooses a directory in the file chooser, the settings dialog shall
update the music files text box.

When the user chooses a different music root directory in the settings dialog,
MC Mus shall stop accessing the previous music root directory if it was security
scoped, save the new music root directory to user defaults as a security-scoped
bookmark, start accessing it, load the new music library in the background and
update the app when the new music library has loaded.
