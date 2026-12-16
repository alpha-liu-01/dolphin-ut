# Stage 4: the game window on Phosh

Stage 4 of `roadmap.md`. Started 2026-12-15, ahead of the stage 3 checks, after the user's report.

## The report

With stage 3's build, a game on Phosh was unplayable:
- **Portrait:** the picture and the touch controls were stretched onto the right half of the screen, the game's top towards the phone's right side.
- **Landscape:** the picture still sat on the right half, stretched differently and squeezed in width.
- **The touch controls** were much bigger than they should be and scattered.
- **After the phone was rotated to landscape and back,** the library's cover art was corrupted.

## Causes and changes

**1. A turned buffer.**
- `Emulator::Boot` called `PreferLandscape()`, which called `QWindow::reportContentOrientationChange(Qt::LandscapeOrientation)`. On Lomiri (Mir) that is a hint, and Lomiri turns the window to landscape.
- Qt's Wayland plugin instead turns a content orientation into `wl_surface.set_buffer_transform`, so phoc drew the game's buffer turned by 90° in a portrait output: the game's top to the right.
- `PreferLandscape()` is now virtual. `LomiriIntegration` keeps the hint; the default (Linux) only logs the screen, and the game window follows the shell's rotation (auto-rotate).
- The trace now shows `wl_surface.set_buffer_transform(0)` on every surface.
- Decision 2's rotated presentation (landscape while the output stays portrait) remains to do. It must swap the buffer's size and turn the touch points to match, which this hint never did.

**2. Logical sizes taken for device pixels.**
- `GameWindow::PhysicalSize()` and `Emulator::MakeWindowSystemInfo()` used the platform window's geometry as the size in device pixels. Under Lomiri (scale 1) it is. On Wayland, Qt keeps it in the surface's logical pixels: 360×800 under Phosh at scale 3.
- So Dolphin rendered at a third of the panel's resolution. The touch overlay, which sizes its controls from the screen's short side in device pixels (1080), laid them out in a window it believed was 360×800: about three times too big and in the wrong places.
- `GameWindow::PhysicalSizeOf(window)` now multiplies that geometry by the platform window's device pixel ratio, and everything that needs device pixels uses it: the render surface, the overlay, Dolphin's presenter and the fullscreen check. At ratio 1 (Ubuntu Touch) nothing changes.
- The fullscreen check no longer loops either. It compared a logical size with the physical screen, and asked for fullscreen again three times after every resize.

**3. Covers corrupted after a rotation.**
- Stage 2's stand-in `LomiriShape` drew every cover through a `MultiEffect` (a rounded mask on a layer, a blurred drop shadow). Its buffers are made again at every size, and a rotation changes every card's size.
- The corruption could not be reproduced over ssh: Phosh ignores a transform asked through `org.gnome.Mutter.DisplayConfig.ApplyMonitorsConfig`, even with the orientation locked. The setting was put back to `false` afterwards.
- So the effect is gone rather than debugged. `LomiriShape` shows its source image directly in a clipping item (cropped as before), with a plain offset rectangle as the drop shadow. A cover now has square corners.
- This also saves one GPU effect per cover in the library.

## Checked on the phone

The phone was in landscape (transform 3):
- **The game** (`--start` Need for Speed: Most Wanted, Vulkan), with `WAYLAND_DEBUG` traced:
  - `game window size 2400x1080 (scale 3)`, where stage 3's build logged 360×800;
  - Qt's `wp_fractional_scale_v1.preferred_scale(360)` (3.0) and `wp_viewport.set_destination(800, 360)` for the game surface, so a 2400×1080 buffer fills the screen;
  - `set_buffer_transform(0)`.
- **The library** in landscape: its cover drawn without the effect, at 2400×939 device pixels.
- **The Ubuntu Touch build** still builds.

**For the user:**
- a game in portrait (the picture in the top half, the controls below, as the Android app's portrait layout) and in landscape;
- the touch controls' size and places;
- the library after rotating to landscape and back.

**The user, 2026-12-15:** a game in portrait and in landscape works, and the covers no longer corrupt after a rotation.

## The game stayed paused after unlocking

**The user:** locking during a game paused it, but after waking the phone Dolphin looked completely frozen.

**The log** (the user journal; the app's output when started from the app grid):
- `14:10:42.856 session locked`, then `paused (session locked)`, then `application state: inactive`.
- On waking, in the same millisecond: `14:11:43.537 session unlocked`, then `application state: active`.
- After that, rotations only: no `perf:` line, no "resumed".

The process was fine: its main thread idle in `poll`, its cgroup not frozen by mobile-power-saver.

**Cause:**
- On unlocking, `OnSessionLockedChanged` saw the app still inactive and, with "Pause when the app is not active" on, left the resume to the app-state handler.
- That handler resumes only a pause it made itself (`m_paused_by_app_state`), and this one was the lock's.
- So nothing resumed the game. It stayed paused with no menu shown, which looks frozen.

**Change** (`Emulator.cpp`): the two pauses hand over to each other, in whichever order the events arrive.
- **Unlocked while still inactive:** the pause becomes the app state's (`unlocked: resumes when the app is active`).
- **Active while still locked** (`m_session_locked`): it becomes the lock's (`active: resumes when the session is unlocked`).
- A manual pause or resume, and the end of a game, clear both.

Built and installed; the user's lock test is pending.

**The user, 2026-12-15:** after the fix, locking and unlocking resumes the game.

## Settings from the in-game menu were hidden behind the game

**The user:** Settings from the in-game menu opened "in a different window" and the game looked frozen. The settings were only reachable through Phosh's app switcher.

**Cause:**
- The in-game Settings (and the Skylanders and Infinity pages, and Dolphin's questions) show the library window over the paused game (`Emulator::BeginOverGame`).
- Lomiri stacks an app's windows over its fullscreen window. phoc shows only an output's fullscreen window.
- So the library was mapped and focused, but hidden behind the fullscreen game.

**First change, dropped.** The game window left fullscreen (maximized) while covered, then asked for fullscreen again.
- With the settings over it, that worked.
- Afterwards phoc answered the same `unset_maximized` + `set_fullscreen(wl_output)` that works at the game's start with a configure of the maximized size, 360×753. That happened before and after the window was active again, and also on the fullscreen check's retry, so the game was left maximized under the top bar.
- It also resized the video backend's surface twice for nothing.

**Change** (`Emulator.cpp`, `PlatformIntegration::StacksOverFullscreen()`, true only for Lomiri):
- Where the shell doesn't stack over a fullscreen window, the library is shown with `showFullScreen()` while it is over the game: the output's newest fullscreen window is the one shown.
- Afterwards it is hidden, then its state reset to none for the next time it is shown.
- The game window is left alone throughout: no state change, no resize.

**Trace** (`--settings-after 8000 --return-after 15000`, `WAYLAND_DEBUG`):
- the library's toplevel is configured 360×800 (fullscreen) while the settings are open;
- the game window gets no configure and no resize, and the fullscreen check doesn't fire;
- the game resumes on closing.

**The user, 2026-12-15:** the settings show on top, and the game resumes fullscreen after them.

## The rest of the stage

### Landscape when the screen stays portrait (decision 2)

**The setting.**
- The Android app's "Screen Orientation During Emulation" (Interface; Dolphin.ini `[Android] EmulationOrientation`): Landscape (0, the default, as Android), Landscape (reverse) (8), Portrait (1), Auto (-1).
- Stage 3.6 hid it, because Lomiri turns the game window itself.
- `ut/tools/gen-settings.py` now keeps it with `visibleIf: Virtual.ORIENTATION_SHOWN`, true only in the Linux build (`SettingsModel.cpp`), plus a description: "Auto follows the phone's rotation. The others turn the game that way even if the screen stays in another orientation."
- It is bound to the Android app's own key, so a user data backup carries it between the two apps.

**How it works.** `GameWindow::SetContentOrientation()`, called by `Emulator::ApplyGameOrientation()` at the game's start and when the settings over the game close (where the platform doesn't turn the window: `PlatformIntegration::OrientsGameWindow()`, true only for Lomiri):
- **The transform.** It is worked out against whether the screen is portrait at the time (`UpdateBufferRotation`, the same table as QtWayland's `updateBufferTransform`): Landscape → 270 on a portrait screen, 0 on a landscape one; Landscape (reverse) → 90 or 180; Portrait → 0 or 90; Auto → 0. It is set on the game window's `wl_surface` with `wl_surface_set_buffer_transform` (`ApplyBufferTransform`) when it changes and on every expose and resize. The first version left it to Qt; see "Corrupted after a turn" below for why that failed. The cause of the very first report was a transform without the rest.
- **The rendering.** `GameWindow` It renders at the turned size (`RenderSize()`: the window's device pixels, transposed for 90 and 270) and tells the emulator and the overlay. Again when the screen turns (`QScreen::orientationChanged`) or the window resizes.
  - Under Landscape the picture stays 2400×1080 whether the phone is held upright or turned; only the transform changes.
  - Dolphin's portrait layout (the picture in the top half) applies only when the rendered picture is upright.
- **Touches.** `GameWindow::TouchTransform()` maps a touch point (window-relative, logical) to the picture's device pixels. `TouchOverlay::HandleTouch()` takes that transform in place of the pixel ratio.
  - For 270: picture (x, y) = (window y, window width − window x). This is from the first report: with 270, the picture's top was at the phone's right.
  - 90 and 180 follow from it.
- **Motion.** The phone's sensors follow the picture: `PhoneSensors::SetLandscape(width > height)` gets the rendered size.
- **Not checked on screen yet:** the phone was locked. The user's checks are listed below.

**The user's first test, and the changes after it:**
- **"In portrait, Dolphin starts landscape."** That was the setting's default, Landscape, as in the Android app. Under Phosh, with the shell's own auto-rotate, following the phone is what the user expects.
  - The port's defaults (`PortDefaults.cpp`, applied once per user folder) set it to Auto (-1) on Linux only, as version 2 of the defaults, and only if the user hasn't chosen one.
  - Landscape stays available for a phone whose rotation is locked.
- **Corrupted after a turn.** "When the phone rotates to landscape, the picture and the virtual buttons are all corrupted."
  - The first version reported the orientation to Qt with `reportContentOrientationChange` and computed the size and touches itself.
  - The journal of that session shows the picture turned 270 → 0 degrees and the size kept at 2400×1080 on each turn: right.
  - A `WAYLAND_DEBUG` trace shows why it still failed: Qt sent `set_buffer_transform(3)` (270) at the start and never again. QtWayland's `updateBufferTransform` takes the screen's orientation from wl_surface's preferred buffer transform, and phoc sent none, so Qt went on treating the screen as portrait, kept 270 for Landscape in a landscape screen, and the compositor turned the landscape picture once more.
  - Reporting the orientation to Qt again would not help, for the same reason. So `GameWindow` sets the transform itself, as described above, and Qt's content orientation stays at its default.
  - Second trace, the user turning the phone while it ran: `set_buffer_transform(3)` upright and `(0)` in landscape on every turn, the picture 2400×1080 throughout.
  - On each turn the screen's orientation arrives before the window's new size. The orientation handler had reported a size from the old window, flipping the video backend's surface to 1080×2400 and back. It now only sets the transform, and the resize reports the size.
- **The user:** picture and touch controls right in every position.

### The on-screen keyboard in the library

**The user:** the library's search brought up no keyboard.

**Cause:**
- Droidian's session sets `QT_IM_MODULE=textinputv3`, which is a Qt 5 plugin (`qt5-text-input-v3`; Qt 6's `platforminputcontexts` has only compose and ibus).
- Qt 6's Wayland plugin takes any other name than its own as a request for a client-side input context plugin, finds none, and is left without one, so squeekboard never heard from the app.
- Qt 6's Wayland plugin has text-input v1, v2 and v3 itself; phoc offers v3.

**Change** (`main.cpp`, Linux only): `QT_IM_MODULE=textinputv3` becomes `wayland` before the application starts.

**The user:** the keyboard comes up, and typing filters the library.

**Superseded under Phosh** (`stage6-input.md`, "The on-screen keyboard came up by itself"): QtWayland 6.8's text-input-v3 enabled every focused window, so the keyboard came up over the game too. Under Phosh, Qt's text input is now off and the app shows squeekboard itself.

### A second Dolphin

Earlier today a test instance started beside a running one hung on the shared user folder. Now, without `-u`:
- `main()` calls `PlatformIntegration::ClaimInstance()` once the application exists.
- On Linux the first instance registers its app ID (`io.github.alphaliu01.dolphin-mobile`) on the session bus and exports `io.github.alphaliu01.DolphinMobile1.Raise(activation token)` at `/`.
- A second start finds the name taken, calls `Raise` with its `XDG_ACTIVATION_TOKEN` (Phosh gives one to the apps it starts), logs "another Dolphin is running", and ends.
- The first sets the token as `XDG_ACTIVATION_TOKEN` (Qt's Wayland plugin activates with it, then unsets it) and activates the window being shown: the library over a game or without one, else the game.
- Ubuntu Touch returns true at once: Lomiri starts an app only once.
- `-u` (another user folder; the test runs) skips the guard.

### Checked without changes

- **Audio.** Dolphin logged no audio error during the user's game earlier today (the user journal of that boot). Its default backend plays through PulseAudio, Droidian's 14.2. Latency and dropouts are the user's to judge.
- **On-screen keyboard.** The game window is a plain `QWindow` with no focus object that takes text, so Qt doesn't enable `text-input-v3` for it and squeekboard has no reason to appear. Text during a game is typed in the settings over the game (the library window), which stage 2 covers. For the user to confirm.
- **The camera hole.** In landscape the panel is 20:9. A 4:3 or 16:9 picture is centred with bars at both ends, where the hole is, and the touch controls' defaults are the Android app's, made for phones with holes too. Nothing changed.

## User checks

**Done (the user):**
- Landscape, upright and turned: picture and touch controls right in every position.
- The library's search brings up the keyboard.

**Then (the user, 2026-12-15), all pass:**
1. **Auto,** now the default on Linux: the portrait layout upright, the landscape picture when turned.
2. **Reverse and Portrait.**
3. **Second start:** with Dolphin open, tapping its icon brings the open one to the front.
4. **During a game:** no keyboard, and clean sound.

Stage 4 is done.

**Seen on the way.** A Dolphin started from the app grid was still running (pid 3951, 7 minutes), and a test instance started beside it hung on start-up: both use the same user folder. With the user's agreement it was closed with SIGINT. The app has no guard against a second instance.
