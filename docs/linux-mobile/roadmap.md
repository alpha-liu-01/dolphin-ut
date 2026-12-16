# Dolphin for Linux with a mobile shell: overview and roadmap

Written 2026-12-15 on branch `linux/mobile-shell`, made from `ut/wayland` at `1593cea0b5`. Sources:
- this repository's Ubuntu Touch port (`docs/ut-port/`, `Source/Core/DolphinUT/`, `ut/`);
- the Droidian port of the same phone, `../stone-droidian/docs/` (mainly `roadmap-04-display.md` and `roadmap-05-hardware.md` items 11, 16, 20, 24 and 26–28).

Nothing was built or run for the first version of this document. Stage 0 (`stage0-probe.md`) then checked the Droidian facts on the phone, and the tables below are corrected to match.

## Goal

Run dolphin-ut's touch frontend, with the same features as on Ubuntu Touch, on Linux phones whose shell is not Lomiri:
- **First target:** Droidian with Phosh on the Redmi Note 12 5G (Halium 14, Adreno 619 through libhybris).
- **Second target:** mainline-kernel distributions such as Mobian or postmarketOS, with Phosh or Plasma Mobile. Their GPU drivers are Mesa's (freedreno, Turnip, Panfrost).

The Ubuntu Touch build keeps working. The aim is one frontend with two platform layers, not a fork of the frontend.

## Conclusion

The render path already fits. Dolphin draws on Wayland through upstream PR #14962 (stage 2 of the UT port). phoc is a Wayland compositor like Lomiri, and on Droidian the GPU paths are the ones the UT port already uses:
- GLES 3.2 through libhybris' Wayland EGL;
- the built-in Turnip on KGSL. Its patch `0000` (presenting through `android_wlegl`) was written for phoc on Droidian in the first place (stone-droidian item 26).

What doesn't carry over is everything Lomiri-specific around that path:

| Part | Lomiri today | On Phosh and other shells | Size |
| --- | --- | --- | --- |
| QML toolkit | `Lomiri.Components`: 21 of 22 pages, with 134 `units.gu`, 80 `theme.palette`, 114 `PopupUtils` calls and 36 `Dialog`s | No Qt 6 Lomiri toolkit in Debian or Droidian (stage 0); Qt Quick Controls 6.8 and Kirigami 6.13 are there | **Large.** Stage 2 |
| File import and export | `Lomiri.Content` (content-hub), 3 pages | Plain folders, plus the xdg-desktop-portal file chooser | Medium |
| Keep the display on | `com.canonical.Unity.Screen.keepDisplayOn` | Wayland `idle-inhibit` on the game surface, or a portal or `org.freedesktop.ScreenSaver` inhibit | Small |
| Rumble | `com.lomiri.hfd` | feedbackd (`org.sigxcpu.Feedback`), or evdev force feedback on the vibrator | Small |
| Restart | `lomiri-app-launch` with `APP_ID` | Re-exec the program | Small |
| App identity, folders | `APP_ID` → `~/.local/share/<package>`, `~/.config/<package>` | A fixed app id and XDG folders | Small, but a decision (data location) |
| Scale | `GRID_UNIT_PX` | Wayland buffer scale (3 on this phone under Phosh) | Small in QML; the game surface's resolution must be checked |
| Landscape | Lomiri rotates the app on request | Phosh has no per-app orientation; only the global auto-rotate | **A decision,** stage 4 |
| Motion sensors | sensorfwd (D-Bus plus `/run/sensord.sock`) | Droidian: the same sensorfwd (stone image: sensorfw 0.15.3). Mainline: IIO, with nothing for raw gyro data | Droidian free; mainline needs a new backend |
| CPU boost | `uclamp_min` directly, then UTDeck's `Boost1` | `uclamp_min` directly (works as the user on Droidian, stage 0); a power profile hold (on Droidian served by mobile-power-saver) | Small |
| CPU clocks | UTDeck's `Performance1` | Not there; the setting stays hidden (it already is when the service is missing) | None |
| Packaging | Click, AppArmor `unconfined` | `.deb` for Debian-based systems; Flatpak later | Medium |

On Halium, three problems sit outside Dolphin, in the system. The stone-droidian image has fixes for all three, but stock Droidian doesn't:
- phoc waits on the previous frame's present fence;
- the GPU governor's `mod_percent` is left at 100;
- there is no Vulkan unless Dolphin brings its own Turnip.

Stage 5 lists them, so a slow result on a stock Droidian phone isn't mistaken for a Dolphin problem.

## The targets

| Item | Droidian on the Redmi Note 12 5G | Mainline (Mobian, postmarketOS) |
| --- | --- | --- |
| Base | Debian 13 (trixie): systemd 257, Mesa 25.0.7, Xwayland 24.1.6 (stone-droidian notes) | Debian 13 or Alpine |
| Shell | Phosh 0.49 on phoc. phoc uses the hwcomposer backend, with no `linux-dmabuf` | Phosh or Plasma Mobile, on DRM/KMS with `linux-dmabuf` |
| GLES | 3.2 from the vendor's Adreno blob, through libhybris (`EGL_PLATFORM=wayland`) | Mesa freedreno: GL 4.x and GLES 3.2 on Adreno 6xx |
| Desktop GL | Only through Zink (`zink-run`, stone image) | Mesa |
| Vulkan | Stock Droidian: none. Stone image: `mesa-vulkan-turnip-kgsl` (Turnip 26.3.1, Vulkan 1.3, Debian's Khronos loader) | Mesa Turnip (msm), PanVK on recent Mali |
| Scale | Wayland scale 3 (logical 360×800) | Per device |
| Sensors | sensorfwd 0.15.3 (stone image), and hadess-sensorfw-proxy for iio-sensor-proxy clients | iio-sensor-proxy (orientation only), raw IIO in sysfs |
| Haptics | feedbackd 0.8.1 on the AIDL vibrator | feedbackd |
| Power | mobile-power-saver: it freezes apps' cgroups with the screen off, serves the power-profiles API, and the phone never suspends | Distribution's own policy; often suspends |
| Gamepads | evdev nodes, all `root:android_input 0660`, and the user is in `android_input` (stage 0). No `uaccess` ACLs (no `TMPFS_POSIX_ACL`), and none needed | evdev with `uaccess` |
| Qt 6 | 6.8.2, a GLES build of Qt Gui (`libqt6gui6-gles`). It draws on libhybris' EGL at 117 fps (stage 0) | Distribution Qt 6 |

**Realistic mainline devices:**
- Snapdragon 845 phones (OnePlus 6/6T, Pixel 3, Poco F1) and newer mainline Snapdragons are realistic: Adreno 630+ with freedreno and Turnip.
- The PinePhone (Mali-400) and the Librem 5 (Vivante GC7000) are too weak for Dolphin.
- The PinePhone Pro (Mali-T860, GLES 3.1, no Vulkan) is marginal at best.

## How the pieces fit

```
 dolphin-mobile (Qt 6 Quick, QT_QPA_PLATFORM=wayland)
   ├── frontend QML ──── toolkit (stage 2) ───────────────┐
   ├── platform layer: Lomiri | freedesktop (stage 3)     │
   └── game window (QWindow, wl_surface, stage 4)         │
         ├── OGL:    wl_egl_window → EGL                  │
         │      Halium: libhybris → Adreno GLES 3.2       │
         │      mainline: Mesa freedreno                  ▼
         └── Vulkan: VK_KHR_wayland_surface         phoc / KWin
                Halium: built-in Turnip (KGSL), android_wlegl buffers
                mainline: system Mesa Turnip, linux-dmabuf
```

The emulation core does not change.

## Rules for this branch

These are the same as the UT port's (`docs/ut-port/roadmap.md`, "Rules for this fork"):
- `AGENTS.md` and `Contributing.md` apply.
- **Emulation behaviour is the user's.** AI agents make no changes that affect how the emulated consoles behave. That includes `DriverDetails` entries, even where Halium's Adreno blob reports `OS_LINUX`.
- **Commits.** The user commits. Agent-written commits carry 🤖 in the message.
- **Host-side only.** The work stays on the host side: window system, GPU plumbing, platform services, packaging, the frontend.
- **Keep it mergeable.** This branch should stay mergeable with `ut/wayland`.
  - Platform differences go behind an interface, not into `#ifdef`s spread through the pages.
  - The UT build is kept building on this branch from stage 1 on.
  - Dolphin.ini's `[UbuntuTouch]` section and the `dolphin-ut` target keep their names for now. Renaming is churn that touches every file, so it is left to a later decision.
- **Halium fixes go to stone-droidian.** System-side fixes for Halium (phoc, wlroots, the governor) belong in stone-droidian, not here. This document only records which ones Dolphin depends on.

## Decisions for the user

**Taken (the user, 2026-12-15):** decisions 1 to 5 as recommended:
1. the compatibility module for `Lomiri.Components`;
2. the rotated presentation when the output stays portrait;
3. a separate user folder for the mobile app;
4. an app id like `org.dolphinemu.dolphin-mobile`;
5. a `.deb` first, then Flatpak.

Decision 6 (a mainline device) is open.

Each stage below names the decision it needs. Here they are in one place, with the recommendation given:

1. **The QML toolkit (stage 2).**
   - **Recommended: a small compatibility module.** It implements the ~25 `Lomiri.Components` types and singletons the pages use (`Page`, `PageHeader`, `ListItem`, `ListItemLayout`, `Dialog` with `PopupUtils`, `OptionSelector`, `units`, `theme`, …) on Qt Quick Controls. It is built only for non-UT targets, so the pages stay identical on both branches.
   - **Alternatives:** a port of every page to Qt Quick Controls or Kirigami (two QML trees to keep in step), or building UBports' Qt 6 `lomiri-ui-toolkit` for Debian (large, and it looks foreign in Phosh).
2. **Landscape (stage 4).**
   - **Recommended:** the game screen and its touch overlay follow the shell's rotation when auto-rotate is on. When the output stays portrait, Dolphin shows the game turned 90° itself, through `wl_surface.set_buffer_transform` and the matching touch transform.
   - **Alternative:** ask the user to turn auto-rotate on, and do nothing.
3. **The user data's location (stage 3).** Either `~/.local/share/dolphin-emu` (shared with a desktop Dolphin on the same system) or a separate folder for the mobile app.
   - **Recommended:** a separate one. The mobile app sets mobile defaults that a desktop Dolphin would then inherit.
4. **App id and name.** Something like `org.dolphinemu.dolphin-mobile` / "Dolphin". Phosh matches the Wayland `app_id` to the `.desktop` file for its icon and app switcher.
5. **Packaging (stage 8).**
   - **Recommended:** a `.deb` for Debian 13 arm64 first (Droidian and Mobian), then Flatpak.
   - **Flatpak on Halium:** the sandbox has no libhybris, so Qt Quick and Dolphin's OGL backend would have no hardware GLES there. Vulkan still works through the built-in Turnip, which needs only `/dev/kgsl-3d0` and phoc's `android_wlegl`.
6. **A mainline test device (stage 9).** None is at hand today.

## Roadmap

Each stage has a goal, steps and an exit check. Later edits add "Implementation notes" and "Events", as in the UT port's documents.

### Stage 0: probe the Droidian phone

**Done 2026-12-15:** `stage0-probe.md`.

**Goal:** facts instead of guesses for the table above, before any code. Read-only, over ssh.

**Steps:**
1. **Qt 6:**
   - which Qt 6 packages and version Droidian ships, and whether Qt 6 is a GLES or a desktop-GL build;
   - whether a Qt Quick window draws on Phosh with libhybris' EGL, and if not, whether `QSG_RHI_BACKEND=vulkan` (the stone image's Turnip) or `QT_QUICK_BACKEND=software` does;
   - whether any `Lomiri.Components` for Qt 6 exists.
2. **The session's environment:** `EGL_PLATFORM`, `HYBRIS_LD_LIBRARY_PATH`, `LD_PRELOAD` (Droidian's `libgtk6216workaround.so`, stone-droidian item 27), `QT_*`, and the scale.
3. **Services on the session and system buses:**
   - feedbackd (the `Haptic` interface and its `Vibrate` call);
   - power-profiles-daemon;
   - xdg-desktop-portal and its backends (FileChooser, Inhibit);
   - sensorfwd;
   - phoc's Wayland globals (`idle-inhibit`, `fractional-scale`, `viewporter`, `text-input-v3`, `android_wlegl`).
4. **Input:**
   - the user's groups and the modes of `/dev/input/event*` and `/dev/uinput`;
   - a USB and a Bluetooth gamepad: the node, its owner, and whether the user can read it;
   - `/dev/uhid` (item 20's rule).
5. **Scheduling:** whether `sched_setattr` with `SCHED_FLAG_UTIL_CLAMP_MIN` works as the user on the Halium 5.4 kernel (on UT it did without root).
6. **Running the existing build:** the 24.04-2.x `dolphin-ut` binary will not run on Debian (different libraries). A first CPU-only run comes with stage 1's build.

**Exit check:** a probe document (`stage0-probe.md`) with the answers, and the table above corrected.

### Stage 1: a Debian 13 arm64 build

**Done 2026-12-15:** `stage1-build.md`.

**Goal:** `dolphin-ut` builds against Debian trixie's arm64 Qt 6 and runs on the phone, before any frontend change. It may still fail at the missing `Lomiri.Components`.

**Steps:**
1. A second cross-build container (`linux/docker/`, `FROM debian:trixie`, arm64 multiarch), next to `ut/docker/`. Droidian's repository is added only if a Droidian-only package is needed at build time; none is expected, because libhybris is opened at run time.
2. `ut/build.sh`'s options, with `--target linux` or a separate `linux/build.sh`, and the build directory `build-linux/`.
3. Fix what Qt 6.8.2 (stage 0) lacks against the 6.10 the UT build uses. `CMakeLists.txt` already asks for `GuiPrivate` only from 6.10.
4. A CMake switch for the platform layer (stage 3) and the toolkit (stage 2): `DOLPHIN_UT_PLATFORM=ubuntu-touch|linux`. The default stays `ubuntu-touch`, so the UT build is unchanged.

**Exit check:** the binary starts on the phone over ssh with `--help` (or the headless test options of the development build), and the UT build on this branch still builds.

### Stage 2: the QML toolkit

**Built 2026-12-15:** `stage2-toolkit.md`. Every page loads on the phone; the touch checks are the user's.

**Goal:** every page loads and works on Phosh with the toolkit chosen in decision 1.

**Steps (for the recommended compatibility module):**
1. List every `Lomiri.Components`, `.Popups`, `.Pickers` and `Lomiri.Content` type, property and signal the pages use, with a script over `qml/`. The rough count above is from `grep`.
2. A QML module `Lomiri.Components` (and `.Popups`, `.Pickers`) under `Source/Core/DolphinUT/qml-compat/`, built only for the Linux platform, on Qt Quick Controls (Basic or Material style, decided by the look on Phosh). It provides:
   - `units.gu()` and `units.dp()` from the logical pixel size (1 gu = 8 logical px);
   - `theme.palette` with the colours the pages read, light and dark from the system's colour scheme;
   - `PopupUtils.open()` and `close()` over `Popup`/`Dialog`.
3. `Lomiri.Content` isn't imitated. The three pages that use it (import, share, user data) get a platform-specific part: on Linux, a folder chooser through the xdg-desktop-portal (QtQuick.Dialogs, or a D-Bus call) and plain copies.
4. Check each page on the phone: the library, game details, settings (all generated menus), controllers and mapping, the GPU driver page, cheats, Riivolution, the Wii system, conversion, user data, figures, achievements and the developer page.
5. Text fields with squeekboard: Qt's `text-input-v3` support and squeekboard on phoc.

**Exit check:** every page opens, every dialog opens and closes, and text entry works with the on-screen keyboard. A game starts from the library.

### Stage 3: the platform layer

**Done 2026-12-15:** `stage3-platform.md`. The app id is `io.github.alphaliu01.dolphin-mobile` (see there).

**Goal:** `LomiriIntegration` becomes an interface with two implementations, Lomiri and freedesktop. The rest of the frontend no longer reads `APP_ID` or calls Lomiri's D-Bus services.

**Steps:**
1. **The interface:** keep the display on, vibrate, restart, prefer landscape, the scale, app identity and folders. `Storage::PackageName()` and the `APP_ID` reads in `Storage.cpp` move behind it.
2. **Keep the display on:**
   - Wayland's `zwp_idle_inhibit_manager_v1` on the game surface while a game runs (phoc, KWin and Mutter have it);
   - otherwise `org.freedesktop.portal.Inhibit` (idle);
   - otherwise `org.freedesktop.ScreenSaver.Inhibit`.
3. **Vibration:**
   - feedbackd's haptic interface with a one-step pattern for the rumble length;
   - where feedbackd is missing, evdev force feedback on the first `FF_RUMBLE` device that isn't a gamepad (mainline vibrators, such as `pm8xxx-vibrator`).
   - The controller rumble already goes through `Controllers::SetVibrator`.
4. **Restart:** `execv()` of `/proc/self/exe` with the same arguments, after the save it already does.
5. **Folders (decision 3):**
   - the user folder;
   - `Documents/Dolphin/Games` and `Pictures/Dolphin`, as on UT;
   - `QCoreApplication`'s names from the app id (decision 4).
6. **A `.desktop` file and an icon** whose name matches the Wayland `app_id` (`QGuiApplication::setDesktopFileName`), so Phosh shows the icon in the app switcher.
7. **Pause and screen-off:**
   - On Phosh, Qt's application state follows focus, and the emulator already pauses on `ApplicationInactive` and `Suspended`.
   - With the screen off, mobile-power-saver freezes the app's cgroup and thaws it for 30 s every 5.5 min. Without a pause, the game would run in bursts with audio underruns.
   - Pausing on the session lock (`org.gnome.ScreenSaver.ActiveChanged`, or logind's `LockedHint`) covers it.

**Exit check:** on Phosh the display stays on during a game, rumble is felt, restart works, the app has its icon in the switcher, and locking the phone pauses the game. The UT build still behaves as before (UT keeps its own implementation).

### Stage 4: the game window on Phosh

**Done 2026-12-15:** `stage4-game-window.md`.

**Goal:** a game fullscreen, at the panel's native resolution, in landscape, with the touch overlay where it is drawn.

**Steps:**
1. **Fullscreen:** `showFullScreen()` through `xdg_toplevel.set_fullscreen` on phoc. Phosh's top bar and home bar must go, and Phosh's swipe-up gesture must still leave the game.
2. **Native resolution under scale 3:**
   - `Emulator.cpp` passes `devicePixelRatio()` as `render_surface_scale` and sizes the surface in physical pixels.
   - Check that the EGL window and the Vulkan swapchain are 2400×1080 (not 800×360 scaled up by phoc), and that `wl_surface.set_buffer_scale` matches the buffers Dolphin attaches.
   - With fractional scales (other devices), `wp_fractional_scale_v1` with `wp_viewporter`, or Qt's handling of it.
3. **Landscape (decision 2):**
   - with auto-rotate on, the window gets landscape sizes from phoc, and the existing resize path follows;
   - with the output in portrait, the rotated presentation through `wl_surface.set_buffer_transform`, both backends, and the touch overlay's coordinates turned to match.
4. **The camera cutout.** Phosh knows the cutout through gmobile's `halium.json`, but clients don't. Decide whether the overlay's default layout keeps clear of a corner. A layout question, not emulation.
5. **The on-screen keyboard** must not appear during a game. In-game text (cheats, the menu's text fields) works with squeekboard.
6. **Audio:** cubeb on PulseAudio (Droidian's 14.2), and on PipeWire (mainline). Check latency and underruns.

**Exit check:** a GameCube game and a Wii game at full screen and native resolution in landscape, with the overlay working, on both the GL and Vulkan backends.

### Stage 5: the GPU paths

**Done 2026-12-15:** `stage5-gpu.md`.

**Goal:** both backends at their best on Droidian, and the right choices offered on each system.

**Halium (Droidian):**
1. **OGL:** GLES 3.2 through libhybris' Wayland EGL, as on UT. Check `EGL_PLATFORM` and `HYBRIS_LD_LIBRARY_PATH` in an app started from Phosh (stone-droidian sets the latter system-wide, `60-stone-hybris.conf`).
2. **Vulkan, the built-in Turnip:**
   - It's the default where `/dev/kgsl-3d0` exists and phoc offers `android_wlegl`.
   - Adopt stone-droidian's direct-to-gralloc presentation (UTDeck's Mesa `0012` and `0018`, stone-droidian item 28 A). There it cut a full-screen GTK client's GPU time from 25 % to 9 %, the case of a full-screen emulator whose last pass draws into the swapchain image.
   - Measure Dolphin with the copy and the direct path (`UTDECK_WLEGL_DIRECT=0`) on the same games, as stone-droidian did with `stone-gpumeasure.py`.
3. **A system Turnip** (the stone image's `mesa-vulkan-turnip-kgsl`) as a choice on the GPU driver page, next to the built-in one.
4. **Vendor Vulkan.** The vendor's `vulkan.adreno.so` through libhybris isn't available on Droidian: its libhybris has no Vulkan, and installing one as the system `libvulkan.so.1` broke phoc (stone-droidian item 26). The UT port's driver-package path (`ut/vkdriver`, `lib/hybris`) is hidden on Linux until a private, bundled libhybris Vulkan is shown to work.
5. **The low GPU priority setting:** check against phoc, which renders through the vendor's GLES.
6. **Outside Dolphin, recorded only.** Without stone-droidian's two fixes, measurements on stock Droidian are capped by the system, not by Dolphin:
   - wlroots `+stone1`: phoc no longer waits on the previous frame's present fence; about 45 → 110 fps for a test client;
   - `mod_percent` 200 for the GPU governor.
   Offering them to Droidian is the user's call.

**Mainline:**
7. System Mesa for both backends: freedreno (GL or GLES) and Turnip on msm. Nothing bundled is offered, since the built-in Turnip already refuses without `/dev/kgsl-3d0`.

**Both:**
8. **The `DriverDetails` question:** the Adreno blob on Halium reports `OS_LINUX`. As on UT, the entries that would apply are the user's to decide and write.

**Exit check:** a table of backend × driver × game (speed, correctness) on the Droidian phone. The GPU driver page offers only what works on the running system.

### Stage 6: input

**Done 2026-12-15:** `stage6-input.md`. A connecting gamepad is mapped again, motion reaches a Wii game, and the on-screen keyboard and the fullscreen game work with Phosh. IIO motion for mainline phones moves to stage 9.

**Goal:** gamepads and Wii Remote motion as on UT.

**Steps:**
1. **Gamepads (evdev, SDL3):**
   - On Droidian, without tmpfs ACLs, `uaccess` gives the user nothing. Find out how a gamepad's node is owned (stage 0). If the user can't open it, a udev rule (`input` group, or `TAG+="uaccess"` once the kernel has ACLs) goes to stone-droidian, and the app's setup notes say so for other systems.
   - Bluetooth gamepads through `uhid` (stone-droidian item 20's rule).
2. **Motion on Droidian:** `PhoneSensors` talks to sensorfwd as on UT. Check that the stone image's sensorfw 0.15.3 gives the accelerometer and gyroscope at the rate stage 6.6 measured.
3. **Motion on mainline:** a second backend reading the accelerometer and gyroscope from IIO (`/sys/bus/iio/devices/iio:device*`, `in_accel_*_raw` and `in_anglvel_*_raw` with their scales), polled. iio-sensor-proxy gives only an orientation. It stays behind the same `PhoneSensors` interface, with the axes mapped to the screen's rotation.
4. **Hardware keys:** the volume keys (Phosh uses them for volume); whether the overlay's hotkeys need them.

**Exit check:** a USB and a Bluetooth gamepad play a game, and a Wii game reads tilt and pointer from the phone's sensors on Droidian.

### Stage 7: CPU performance

**Goal:** the CPU boost works without UTDeck's services.

**Steps:**
1. **uclamp:** `CpuBoost` sets `uclamp_min` directly, as on UT; on Droidian's 5.4 kernel that should work (stage 0). On mainline kernels without `CONFIG_UCLAMP_TASK`, the boost page says so. The `Boost1` fallback stays, and simply finds no service.
2. **power-profiles-daemon:** `net.hadess.PowerProfiles.HoldProfile("performance", …)` while a game runs, released when it stops (Phosh has a power profile switch). Check what the profile changes on Droidian; mobile-power-saver also sets CPU and devfreq parameters (only with the screen off, according to stone-droidian item 16).
3. **CPU Clocks** stays hidden where `Performance1` doesn't exist (`CpuClocks::Available()`).
4. **Measure:** Need for Speed and one Wii game with the boost off, uclamp only, and uclamp with the performance profile.

**Exit check:** the boost's App Log line shows every thread clamped on Droidian, and the measurement table.

**Done 2026-12-15:** `stage7-cpu.md`. The 5 refused threads were Mesa's background threads (nice 19); they are no longer boosted, and every other thread is clamped. No power profile hold: mobile-power-saver doesn't implement holds, and the performance governors would slow the GPU. The boost hides itself on kernels without uclamp.

### Stage 8: packaging

**Goal:** an installable app for Debian-based mobile systems (decision 5).

**Steps:**
1. **A `.deb`** (`linux/debian/`) for arm64 trixie:
   - `dolphin-ut`'s release build, `Sys/`, the built-in Turnip in `/usr/lib/<app>/turnip/`, the `.desktop` file and icon, and AppStream metadata;
   - dependencies on Debian's Qt 6 packages and on the compatibility module (bundled, not a separate package).
2. **A clean install on Droidian** (simulate with `apt -s` first, after stone-droidian's build accident), then the first start.
3. **Later, Flatpak:**
   - a mobile variant of upstream's `Flatpak/` manifest;
   - with `--device=dri` and `/dev/kgsl-3d0` access for the built-in Turnip;
   - the GLES limit noted in decision 5.

**Exit check:** the `.deb` installs on a fresh Droidian image and Dolphin starts from Phosh's app grid.

**Built 2026-12-15:** `stage8-packaging.md`. `linux/package-deb.sh` makes `dolphin-mobile_<version>_arm64.deb`; it installs on the phone, and its dependencies resolve on a stock Debian trixie. Starting it from the app grid is the user's check. Flatpak is still to do.

### Stage 9: mainline devices

**Goal:** the same build on a mainline phone (decision 6).

**Steps:** stages 4 to 7 again on that device:
- Mesa backends;
- `linux-dmabuf` presentation, and no built-in Turnip offered;
- IIO motion;
- uclamp support in that kernel;
- Plasma Mobile as a second shell if the device has it.

**Exit check:** the stage 5 table for that device.

## Risks

1. ~~**Qt Quick on Halium.**~~ Closed by stage 0: Droidian's Qt 6.8.2 is a GLES build and draws on libhybris' EGL.
2. **No per-app landscape in Phosh.** Either users keep auto-rotate on, or the rotated presentation (decision 2) has to work with both backends and with the touch overlay.
3. **The size of the toolkit work.** The compatibility module has to imitate enough of `Lomiri.Components`' behaviour (list items with actions, pickers, the page stack's header) for 22 pages. If it grows past a few thousand lines, porting the pages may be cheaper.
4. **System-side limits on stock Droidian:** the fence wait, the GPU governor and gamepad permissions. Dolphin can only document them; the fixes live in stone-droidian.
5. **mobile-power-saver.** It freezes apps with the screen off, which is fine once the game pauses on lock (stage 3, step 7). Anything else it does to a running game is untested.
6. **Mainline GPUs.** Only Adreno 6xx-class mainline phones are fast enough, and there is no test device yet.
