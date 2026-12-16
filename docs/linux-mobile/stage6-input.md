# Stage 6: input

Stage 6 of `roadmap.md`. Date: 2026-12-15. Phone: the Redmi Note 12 5G on the stone-droidian image, Phosh. Controller: a Sony DualShock 4 (054c:05c4) over Bluetooth, connected by the user.

## Goal

Gamepads and Wii Remote motion from the phone, as on Ubuntu Touch.

## The controller on Droidian

**Nodes.** Three event devices: `event9` "Wireless Controller" (the gamepad), `event7` "Wireless Controller Touchpad" and `event8` "Wireless Controller Motion Sensors".
- All are `root:android_input 0660` (Droidian's `70-droidian.rules` gives every event node that group), and the user is in `android_input` (stage 0). So the user can read them without `uaccess`, which this kernel can't do (no `TMPFS_POSIX_ACL`).
- `/dev/hidraw0` is `root:android_usb 0660`, and the user is not in `android_usb`. SDL's PlayStation driver (HIDAPI) needs hidraw, so SDL falls back to the evdev nodes. Rumble works through evdev's force feedback (`hid-sony`). The controller's own gyroscope, its light bar and its touchpad as buttons need HIDAPI; giving the user hidraw access is a stone-droidian question (a udev rule), not Dolphin's.

**What Dolphin lists:** `Wayland/0/Keyboard Mouse, evdev/0/fts_ts, evdev/0/uinput-goodix, evdev/0/Wireless Controller, SDL/0/PS4 Controller, UbuntuTouch/0/Phone`.
- The gamepad appears through both evdev and SDL. SDL's has its standard mapping (its `GamepadDefaults`).
- `UbuntuTouch/0/Phone` is the port's phone device: touch and motion.

## Mapping a gamepad that connects

**Found:** nothing was mapped. `Controllers::AutoMap()` maps the first SDL gamepad to GameCube Controller 1 and Wii Remote 1 only when their device isn't usable: none connected, or the touchscreen. A new port's device is Dolphin's first device, which here is `Wayland/0/Keyboard Mouse`: the Wayland seat's aggregate keyboard and pointer, which Phosh always offers, keyboard or not. It counted as usable, so the gamepad was never mapped.

**Change** (`Controllers.cpp`): `Wayland/` devices are not usable for that check, as `XInput2/` (the X11 equivalent) already wasn't. A keyboard mapped on purpose in a port is still a `Wayland/` device and gives way to a gamepad that connects, as with `XInput2`.

**Then:**
- `controllers: GameCube port 1 (was Wayland/0/Keyboard Mouse) mapped to SDL/0/PS4 Controller`, and the same for Wii Remote 1.
- `GCPadNew.ini`: `Device = SDL/0/PS4 Controller`.

The Ubuntu Touch build still builds; the same change helps there, where Lomiri's seat is a `Wayland/` device too.

## Motion from the phone

`PhoneSensors` talks to sensorfwd (`com.nokia.SensorService`) as on Ubuntu Touch. Stage 0 already read the accelerometer (about 109 Hz) and the gyroscope (20 Hz at the default interval) with the UT port's probe script.

**In a game:**
- Super Mario Galaxy (RMGE01), copied to `~/dolphin-dev/games/` and linked into `~/Documents/Dolphin/Games`.
- Wii Remote 1 on "Use Device Sensors (With Pointer Emulation)" (the harness's `motion` test, mode 0, in the test user folder).
- Log: `phone sensors: accelerometersensor started (session 6)` and `gyroscopesensor started (session 7)`; the overlay with its pointer (`pointer 1`).
- The game at 59.9 fps, 100 % speed, apart from one five-second dip to 25 % 27 s in (most likely shaders compiled for the first time).

## Not done here

- **Motion on mainline phones** (roadmap step 3: reading the accelerometer and gyroscope from IIO in sysfs). This phone's sensors are behind Android's HAL, with no IIO devices, and no mainline phone is at hand (decision 6). Untested code for it would be guesswork, so it moves to stage 9, with the device.
- **Hardware keys.** The volume keys belong to Phosh (volume), as they do to Lomiri; the in-game menu opens from the touch overlay's button. Nothing to change.

## User checks

1. **Need for Speed** with the controller: buttons and sticks drive the game (GameCube Controller 1 is the DualShock 4). Passed.
2. **Rumble** in a game that uses it. Passed.
3. **Super Mario Galaxy** with "Use Device Sensors (With Pointer Emulation)": tilting the phone moves the pointer. Passed.
4. **Reconnecting** the controller during a game: failed. The A button and the left stick still worked, the triggers didn't, and opening the in-game Settings then crashed Dolphin. Two separate causes, below. Passed after both fixes.
5. **Search:** the keyboard comes up in the library's search and goes away on Back. Passed (on the second round's build, below).
6. **In-game Settings:** opening them brings up no keyboard. Passed.
7. **Back from the in-game Settings:** the game is fullscreen, and turning the phone to landscape and back fits it to the screen each way. Passed.

## The triggers after a reconnect

**The user's mapping** (Controllers → GameCube Controller 1, set by detection on the mapping page) had `Triggers/L-Analog = `Button 6`&`Trigger L`` (and the same with `Button 7` for R).

**Cause:**
- Over evdev, the DualShock 4 reports L2 both as an axis, which SDL's gamepad mapping names `Trigger L`, and as a digital button that the mapping leaves out. Dolphin's SDL backend offers the left-out raw inputs by number ("Button 6", `SDLGamepad.cpp`'s legacy inputs).
- One squeeze of L2 fired both. Dolphin's `RemoveSpuriousTriggerCombinations` only drops the digital half when the analog press was "smooth" and close enough in time, so detection mapped the two joined by `&`.
- Named inputs such as `Button S` or `Left X` stay the same across a reconnect. After this one, SDL no longer offered "Button 6", so the `&` was never true again.

**Change** (`Controllers.cpp`, `RemoveRawSdlInputsBesideNamed`): after Dolphin's own filter, an SDL raw input (`Button N`, `Axis N±`, `Hat N D`) caught together with a named input of the same device is dropped, keeping the name. A raw input caught alone (a button the gamepad mapping doesn't cover) is kept.

**The user's existing mapping** still has the `&` expressions. Detecting L and R again, or the page's reset to defaults, replaces them.

## The crash in the in-game Settings

**Reproduced** without the controller: with the OpenGL ES backend (Need for Speed has it as a per-game setting in the user's folder), opening the in-game Settings crashed every time. With Vulkan it never did, which is why the earlier tests passed.
- Qt printed "Cannot find EGLConfig, returning null config".
- The core dump: Qt's render thread recreating the library window's EGL surface, through libhybris' `waylandws_CreateWindow` and `WaylandNativeWindow::addBuffer`, into `ServerWaylandBuffer` → `wl_proxy_get_version` on a freed `android_wlegl` proxy.

**Cause, traced with breakpoints on the EGL display calls:**
- Qt and Dolphin share one `EGLDisplay` (`0x5557da40a0`). eglGetDisplay on the same `wl_display` returns the same display, under libhybris as under Mesa.
- `OGL::VideoBackend::InitBackendInfo()` creates a temporary GL context at every start with the GLES backend, to read the driver's features, and destroys it. `GLContextEGL::DestroyContext()` then calls `eglTerminate` on that display, which is Qt's.
- Qt carries on with the surface it has. The library window, hidden during the game, needs a new surface when it is shown over it: on the terminated display there is no config any more, and libhybris uses its freed `android_wlegl`.
- The end of a game terminated it again.

**Change** (`Common/GL/GLInterface/EGL.h`, `EGL.cpp`, `EGLWayland.cpp`): a Wayland GL context never terminates its display (`m_owns_display`, cleared by `GLContextEGLWayland::OpenEGLDisplay`). It's a member flag, not a virtual function: the first try was a virtual override, which `~GLContextEGL()` never reached, because a call from a base class's destructor goes to the base version.
- This is upstream PR #14962's Wayland code. Mesa hands out one display per `wl_display` too, so desktop Dolphin on Wayland should have the same problem with Qt's windows. Something for the user to report on the PR.

**Checked:**
- GLES backend, Settings over the game at 20 s, closed at 30 s: no crash, the game resumes at full speed.
- GLES game stopped at 15 s: the library comes back and draws (a grab at 26 s).
- The Ubuntu Touch build still builds (the same change applies there; Lomiri's Qt also runs on libhybris' Wayland EGL).

**Not the cause, ruled out on the way:**
- The reconnect: a Vulkan run with a reconnect and the Settings afterwards didn't crash, and its open files stayed flat at about 96.
- The save state: slot 9 loaded with `--state-slot` on Vulkan didn't crash either.
- My first reproduction under `gdb` stopped at the JIT's expected `SIGSEGV` (fastmem) and ended the game: that was the "crash on Settings without a reconnect" the user saw then.

## The on-screen keyboard came up by itself

**The user, after test 4 passed:**
1. The keyboard came up although no text field was tapped.
2. Back from the in-game Settings, the game was no longer fullscreen: Phosh's top bar showed, the keyboard was in the way, and the swipe-up gesture didn't work. Turning the phone and back sometimes restored it.

**Cause:** stage 4's keyboard fix (`QT_IM_MODULE=wayland`) gave Qt its own text-input-v3. A trace shows Qt sending `zwp_text_input_v3.enable()` each time a Dolphin window got the keyboard focus: the library at start, the game window (a plain window with no text at all), the Settings, the game again on return.
- QtWayland 6.8.2's `QWaylandTextInputv3::zwp_text_input_v3_enter` calls `enable()` unconditionally, and its `enableSurface`/`disableSurface` are empty functions. So nothing in Qt disables a surface until it loses the focus.
- squeekboard shows whenever text input is enabled. Over the fullscreen game that brought Phosh's top bar with it, and covered the bottom edge where the swipe-up starts.

**Change:**
- **Under Phosh** (`XDG_CURRENT_DESKTOP` contains "Phosh"; `FreedesktopIntegration::ShowsKeyboardItself()`): `main.cpp` sets `QT_IM_MODULE=none`. Qt then binds no text-input-v3 at all (QtWayland binds it only when its Wayland input method is requested) and uses its local compose context.
- **`FreedesktopIntegration::UpdateKeyboard()`**, on every focus change: it asks the focused object `ImEnabled` (a Qt Quick text field that isn't read-only answers yes) and calls squeekboard's `sm.puri.OSK0.SetVisible` when that changes. It hides only a keyboard it showed, so one opened from Phosh stays. With no text-input active, squeekboard types through the virtual-keyboard protocol, which Qt receives as ordinary key presses. Stevia, Phosh's newer keyboard, serves the same interface.
- **Elsewhere** (Plasma Mobile shows its keyboard only through text-input), stage 4's `wayland` stays.

**Checked:**
- A game with the Settings opened at 15 s and closed at 25 s, `WAYLAND_DEBUG`: no text-input request at all (only the registry listing phoc's manager). The game window stayed fullscreen, with no state change and no fullscreen retry. squeekboard's `Visible` stayed false throughout.
- A QML probe: a text input given the focus brings squeekboard up (`Visible` true); a plain item given the focus hides it again.
- The Ubuntu Touch build still builds.

**For the user:**
- The library's search brings up the keyboard, and typing filters the library.
- Back from the in-game Settings, the game is fullscreen with no keyboard.

## The keyboard and the fullscreen game, second round

**The user, on the build above:**
1. Search brought up the keyboard, but leaving search didn't hide it.
2. Opening the in-game Settings brought the keyboard up again.
3. Back from the Settings there was no keyboard, and the swipe-up worked. But turning the phone didn't bring back the portrait layout: the landscape picture stayed in the top 45 % of the screen with the wallpaper below, and the game wasn't fullscreen.

**1, leaving search.** Back sets `searching` false, which hides the search field but leaves it the active focus item. With no focus change, `UpdateKeyboard()` never ran. Change: the stand-in `TextField` and `TextArea` (`qml-compat`) give up the focus when hidden, as Lomiri's do in effect.

**2, the Settings.** When the focus moved to another window, the first focus object there could be one that takes text, so the keyboard came up for a window the user hadn't typed in. Change: `UpdateKeyboard()` doesn't show the keyboard on the focus change that comes with a window change, only on one inside the same window. Hiding is unchanged.

**3, the turn after the Settings.**
- phoc keeps one fullscreen window per output (`output->fullscreen_view`, `view.c`) and fits only that one to the screen when it turns (`output.c`). The library window over the game was fullscreen, so it took that place; when it was unmapped, the place was left empty. The game window was still fullscreen in its own state, but no longer fitted on a turn.
- A first try left fullscreen and asked again. phoc answered with the maximized size (360×753, the top bar showing), as the user saw: a window that becomes fullscreen must have the focus at that moment (`g_return_if_fail(phoc_input_view_has_focus)`).
- phoc takes a `set_fullscreen` from a window that already is fullscreen without that check, and registers it as the output's fullscreen window again. Qt sends nothing for a state it already has.
- **Change** (`GameWindow::RefreshFullscreen()`, from `Emulator::EndOverGame` when the platform doesn't stack the library over a fullscreen game): 100 ms after the library window is hidden, the game window sends `xdg_toplevel.set_fullscreen(nil)` itself, on its own `xdg_toplevel` (QtWayland's `"xdg_toplevel"` native resource; request opcode 11, through `wl_proxy_marshal_flags`).

**Checked** (Need for Speed: Settings at 8 s, closed at 14 s; the output turned with `wlr-randr --transform 90` at 20 s and back at 28 s, unpacked into a scratch folder on the phone, not installed; screenshots with `grim` from the same place; `WAYLAND_DEBUG`):
- After the Settings, the game sent `set_fullscreen(nil)`. Turned, phoc sent `configure(800, 360)`, fullscreen; turned back, `configure(360, 800)`, fullscreen. The game window was 2400×1080 and then 1080×2400.
- The screenshots: the game fills the screen before the Settings, after them, turned to landscape and back, with no top bar.
- Phosh ignores a transform asked through `org.gnome.Mutter.DisplayConfig` (stage 4), but phoc takes one through wlr-output-management. So this test can be run over ssh.
- `dbus-monitor` on `sm.puri.OSK0` during that run: no `SetVisible` call while the Settings opened or closed.
- The library's search, opened and closed with Back by a QML probe that does what the search button and Back do: `SetVisible(true)` on opening and `SetVisible(false)` on Back.
- squeekboard came up once more without any `SetVisible`, when the focus went back to an instance the user had started earlier from an older build. With an instance of this build underneath instead, it stayed hidden.
- The Ubuntu Touch build still builds. There `RefreshFullscreen` isn't called: Lomiri stacks the library over the fullscreen game.

## mobile-power-saver froze the session, Dolphin with it

**The user:** after mapping the controller, Dolphin was stuck on the Controllers page. Swiping its card away in the app switcher did nothing.

**Found:**
- Dolphin's app scope (`app-gnome-io.github.alphaliu01.dolphin\x2dmobile-….scope`) was frozen: every thread in `do_freezer_trap`.
- So were 42 other cgroups of the session, with the screen on and the phone unlocked. The CPU governors were on `powersave`.
- A frozen app cannot answer Phosh's close request, hence the card.
- The same had happened an hour earlier (16:50): Dolphin then hung at start before its first log line, waiting in GTK's start-up for the frozen AT-SPI bus. Turning the screen off and on had thawed it.

**Cause, in mobile-power-saver** (stone-droidian `docs/roadmap-05-hardware.md` item 29):
- It takes "screen off" from logind's `IdleHint` and freezes apps and services 30 s after dozing starts.
- Its `StopDozing` D-Bus method restarts dozing (stop, then start) without checking whether dozing runs at all.
- `headphone-manager` calls it when a Bluetooth device connects. The DualShock 4 connecting at 16:45:59, and another Bluetooth event at 17:00:58, were each followed 30 s later by "Freezing apps" with the screen on.
- Droidian's newer 0.9.10 has the same code.

**Fixed there** (stone-droidian's mobile-power-saver +stone2, patch `0002`): `StopDozing` restarts dozing only while it runs. Installed on the phone, with its pin, the image's lock file and the build drive updated. Calling `StopDozing` with the screen on now logs "not dozing (screen on), nothing to restart", and 36 s later nothing is frozen. The session was thawed by hand (53 cgroups) and the governors set back to `schedutil`.

**What Dolphin itself can and cannot do:**
- **A freeze can't be prevented from inside:** the frozen process runs nothing, and the freezer is set from outside. Dolphin can't detect it either.
- **An MPRIS player** that reports "Playing" would make mobile-power-saver skip the app. But it matches the player's desktop ID as a substring of the scope name, which systemd escapes (`dolphin\x2dmobile`), so `io.github.alphaliu01.dolphin-mobile` would never match. It would also put a media control in Phosh for every game.
- **mobile-power-saver's `suspend-apps-blacklist`** would spare Dolphin. But a package can only override that list as a whole (a gschema override replaces it), so it belongs to the system image, not to Dolphin's package. Not done: with the bug fixed, freezing a locked, paused Dolphin is what should happen.

So the fix is the system's. On a Droidian system without it, a Bluetooth device connecting during a game can still freeze the session. The way out there is the screen off and on.

## Exit check

The user checks above, 1–7: passed (2026-12-15).

**Next:** stage 7, CPU performance.
