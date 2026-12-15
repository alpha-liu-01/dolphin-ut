# Stage 3: the platform layer

Stage 3 of `roadmap.md`. Date: 2026-12-15. Phone: the Redmi Note 12 5G on the stone-droidian image, Phosh, as in the earlier stages.

## Goal

What the frontend asks of the phone's shell and session goes through one interface, with an Ubuntu Touch implementation and one for other Linux shells:
- keeping the display on;
- rumble;
- restarting;
- the app's identity and folders;
- the UI scale;
- the session's lock.

The rest of the frontend no longer reads `APP_ID` or calls Lomiri's services.

## The interface

`PlatformIntegration` (`PlatformIntegration.h`, a `QObject`):

| Member | Ubuntu Touch (`LomiriIntegration`) | Linux (`FreedesktopIntegration`) |
| --- | --- | --- |
| `Create()` | — | — |
| `AppId()` | `APP_ID` | `io.github.alphaliu01.dolphin-mobile` |
| `AppName()` (folders, settings) | the click's package | `dolphin-mobile` |
| `UiScale()` (Dolphin's on-screen UI) | `GRID_UNIT_PX / 8` | 1: Qt's device pixel ratio (3) is already right |
| `Name()` (`platform.name` in QML) | `ubuntu-touch` | `linux` |
| `SetKeepDisplayOn()` | repowerd's `com.canonical.Unity.Screen` | `org.freedesktop.ScreenSaver.Inhibit` / `UnInhibit` |
| `vibrate(ms)` | `com.lomiri.hfd` | feedbackd: `org.sigxcpu.Feedback.Haptic.Vibrate(app id, [(1.0, ms)])` |
| `restart(save)` | helper, then `lomiri-app-launch` | helper, then the same program with the same arguments |
| `sessionLockedChanged(bool)` | — (Lomiri suspends apps itself) | `ActiveChanged` of `org.freedesktop.ScreenSaver` and of `org.gnome.ScreenSaver` |
| `PreferLandscape()` | shared | shared |

- **Which implementation:** one is built, chosen by `DOLPHIN_UT_PLATFORM` (stage 1). CMake adds `LomiriIntegration.cpp` or `FreedesktopIntegration.cpp`, and each defines the static members too.
- **Behaviour on Ubuntu Touch:** unchanged. `LomiriIntegration` is the old class with the orientation code moved into the base class and `GRID_UNIT_PX` moved into `UiScale()`.
- **The pages:** they reach the object as `lomiri`, as before, and also as `platform`, for platform-specific text.

**The callers:**
- **`main.cpp`** creates the implementation and hands it to the `Emulator`, the rumble (`Controllers::SetVibrator`) and the engine.
- **`Emulator`:**
  - uses it for the game window: landscape, keeping the display on, the UI scale;
  - pauses on `sessionLockedChanged`.
- **`Storage`:**
  - takes the app's name and id from it, so no `APP_ID` read is left outside `LomiriIntegration`;
  - on Linux it also sets `QGuiApplication::setDesktopFileName(AppId())`, which becomes the window's Wayland `app_id`.

## Linux, in detail

- **App id.** The roadmap's decision 4 suggested an id "like `org.dolphinemu.dolphin-mobile`". This build is not an official Dolphin release, so the id is under the port author's own name instead, as the click's (`dolphin-ut.alphaliu01`) and UTDeck's services (`io.github.alphaliu01.utdeck.*`) are: `io.github.alphaliu01.dolphin-mobile`. It's one constant in `FreedesktopIntegration.cpp`.
- **Folders (decision 3):**
  - user data in `~/.local/share/dolphin-mobile/`, not desktop Dolphin's `~/.local/share/dolphin-emu/`;
  - Qt's own settings (the library's tab and the like) in `~/.config/dolphin-mobile/dolphin-mobile.conf`;
  - games in `~/Documents/Dolphin/Games` and screenshots in `~/Pictures/Dolphin`, as on Ubuntu Touch;
  - `-u` still overrides the user folder.
- **The `.desktop` file,** `linux/data/io.github.alphaliu01.dolphin-mobile.desktop`:
  - "Dolphin", the Game and Emulator categories, `X-Purism-FormFactor` for Phosh's app grid and `X-KDE-FormFactor` for Plasma Mobile's.
  - Its `Exec` is `dolphin-mobile`, the name the `.deb` will install (stage 8).
  - No file argument yet: the app doesn't open a game given on its command line.
- **Keeping the display on:**
  - `Inhibit(app id, "Playing a game")` while a game runs, and `UnInhibit(cookie)` after.
  - On Phosh, gnome-settings-daemon's proxy turns it into gnome-session's idle inhibitor, held only while the caller's D-Bus connection lives, so a crash can't leave the screen on.
  - KDE serves the same interface. Wayland's `zwp_idle_inhibit_manager_v1` (which phoc also has) was not needed.
- **Rumble:**
  - The game's rumble already comes as 80 ms pulses every 60 ms (hfd-service has no "until stopped"), and feedbackd's `Vibrate` takes one (amplitude, ms) step per call: the same design.
  - The first failure, and a recovery after it, are logged; rumble isn't logged on every call.
- **Restart:**
  - `systemd-run --user --collect` (or a detached shell where there is no systemd) runs a helper. The helper waits up to 30 s for the process to end, then starts `applicationFilePath()` with the same arguments, minus the test aid `--test-restart-after`, which would repeat.
  - `save` false ends at once without saving, as on Ubuntu Touch.
  - `canRestart` is always true here, so the GPU Driver and User Data pages offer "Restart Dolphin".
- **Lock:**
  - `sessionLockedChanged(true)` pauses a running game whatever "Pause when the app is not active" says. With the screen off, mobile-power-saver freezes the app and thaws it for 30 s every 5.5 minutes, which would run the game in bursts.
  - Unlocking resumes it, unless the app is inactive and that setting is on; then the app-state handler resumes it as before.
- **Fonts:** the stand-in maps "Ubuntu Mono" (App Log, cheat codes) to the system's `monospace` (`QFont::insertSubstitution`).

## Platform text

Text that only fits Ubuntu Touch now chooses by `platform.name`:

| Where | Ubuntu Touch | Linux |
| --- | --- | --- |
| User Data → Games | "Import Games in the library moves games here from other apps." | "… copies games here from other folders." (stage 2: the originals stay) |
| User Data → Send a File to Another App | "… to the File Manager (to save it where you like) or another app." | "… saved as a copy in a folder you choose." |
| GPU Driver, built-in Turnip | "… built for Ubuntu Touch." | "… built for Linux phones." |

The CPU Boost description ("Ubuntu Touch has no game mode") is the same text on both platforms. It now reads "the phone has no game mode" (`ut/tools/gen-settings.py`, `settings.json` regenerated; one line changed).

## Checked on the phone

The builds come from `linux/build.sh`; `ut/build.sh` still builds the Ubuntu Touch app, with `LomiriIntegration` as its platform.

- **A game, the real folders** (`dolphin-ut --start ~/Documents/Dolphin/Games/nfsmw.iso`, no `-u`), as the user, with `WAYLAND_DEBUG` filtered to `set_app_id`:
  - every window sends `xdg_toplevel.set_app_id("io.github.alphaliu01.dolphin-mobile")`;
  - the log: `storage: user folder /home/droidian/.local/share/dolphin-mobile/ … (app ID io.github.alphaliu01.dolphin-mobile)`, and the port's defaults applied once in the new folder;
  - `keep display on: inhibit cookie …` as the game window opened;
  - 18 s into the game, gnome-session's `IsInhibited(8)` was **true**, its one inhibitor with app id `io.github.alphaliu01.dolphin-mobile`;
  - after the app ended, **false**.
- **Vibration.** A QML probe (`--qml`) logged `PLATFORM linux, canRestart true, same object true` (`platform` and `lomiri` are one object), then called `platform.vibrate(300)`. Before that, the same D-Bus call as the user returned `true`.
- **Restart** (`--test-restart-after 3000`): "restart: helper started", and 14 s later a new `dolphin-ut` was running, started 9 s before, without the test option. The first try, before the test option was dropped, restarted every few seconds; it was stopped.
- **The launcher.** The stage 2 test launcher is replaced by `~/.local/share/applications/io.github.alphaliu01.dolphin-mobile.desktop` ("Dolphin (test build)", `Exec` the test binary). The icon is installed as `~/.local/share/icons/hicolor/scalable/apps/io.github.alphaliu01.dolphin-mobile.svg`, so its name matches the window's `app_id`.

**Seen on the way, for stage 4.** The game window asks for fullscreen again and again ("game window 360x800 does not cover the screen (1080x2400): asking for fullscreen again"). It compares the window's logical size with the screen's physical size; at scale 3 they never match.

## User checks

**2026-12-15, the user:** 1 and 2 pass (the icon in the grid and the switcher; Vibrate is felt). 3–5 need a game, which stage 4's report made unplayable first. Then 3: the lock paused the game, but it did not resume after unlocking (fixed in stage 4, `stage4-game-window.md`).

**Later the same day, the user:**
- 3 passes after stage 4's fix: the game pauses when locked and resumes after unlocking.
- 4 passes: the screen stays on during a game, with Phosh's blank timeout enabled.
- 5 could not be done from the GPU Driver page: no driver package is installed, and the system's driver is already Turnip (the stone image's `mesa-vulkan-turnip-kgsl`). The restart itself was shown with `--test-restart-after` (above).
- The GPU Driver page still calls the system driver "The phone's own Qualcomm driver", which is wrong on a system whose Vulkan is Turnip. That is for stage 5.

1. **Launcher and switcher:** "Dolphin (test build)" in the app grid has the Dolphin icon, and the open app shows it in the app switcher.
2. **Rumble:** App Log → Vibrate is felt. A game's rumble, with a game and a controller mapping that use it, is felt too.
3. **Lock:** during a game, press the power key. The game pauses (App Log: "paused (session locked)"); after unlocking, it runs again.
4. **The screen stays on** during a game, past Phosh's blank timeout.
5. **Restart:** GPU Driver → choose a driver → Restart Dolphin brings the app back.

The stage 2 checks are still pending as well (`stage2-toolkit.md`).
