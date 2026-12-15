# Stage 1: a Debian 13 arm64 build

Stage 1 of `roadmap.md`. Date: 2026-12-15. Phone: the Redmi Note 12 5G on the stone-droidian image, as in stage 0.

## Goal

`dolphin-ut` builds against Debian 13's arm64 Qt 6.8.2 and starts on the Droidian phone, before any frontend change. The Ubuntu Touch build keeps building on this branch.

## What was built

**The container,** `linux/docker/`:
- `Dockerfile`: `FROM debian:trixie`, amd64 host plus arm64 multiarch. The packages are the same list as `ut/docker`, minus UBports and the click, so the binary needs only what a Phosh image already has.
- `aarch64-linux-gnu.cmake`: the same toolchain file as `ut/docker`'s.
- Droidian's repository isn't used. Droidian ships Debian's Qt 6.8.2 packages and headers, and replaces only the Qt Gui library with its GLES build (`libqt6gui6-gles`, which provides `libqt6gui6 (= 6.8.2+dfsg-9)`). So building against Debian is building against Droidian. The versions were compared on the phone (stage 0): Qt 6.8.2, Qt Quick 6.8.2+dfsg-7, GCC 14.2, Wayland 1.23.1, libvulkan 1.4.309.

**The script,** `linux/build.sh`: the same options as `ut/build.sh` (`--reconfigure`, `--package`, `--release`, `--image`). Build trees go in `build-linux/dolphin` and `build-linux/release`, and the package is `build-linux/dolphin-linux-arm64.tar.gz` (binaries, `Sys`, `Languages`). It adds `-DDOLPHIN_UT_PLATFORM=linux`.

**The platform switch,** in `Source/Core/DolphinUT/CMakeLists.txt`:
- `DOLPHIN_UT_PLATFORM` is `ubuntu-touch` (the default) or `linux`. Anything else stops the configure step.
- It defines `DOLPHIN_UT_PLATFORM_UBUNTU_TOUCH` or `DOLPHIN_UT_PLATFORM_LINUX` for the frontend, and logs `dolphin-ut frontend platform: …`.
- Nothing uses it yet; stages 2 and 3 do.

## What Debian 13 needed

The first build stopped in two files out of about 2050 steps:

| File | Error | Change |
| --- | --- | --- |
| `CpuBoost.cpp` | `expected unqualified-id before numeric constant` at the three `SCHED_FLAG_*` constants. glibc 2.41 (Debian 13) now defines them as macros in its own headers; Ubuntu 24.04's glibc 2.39 doesn't. | Renamed to `FLAG_KEEP_POLICY`, `FLAG_KEEP_PARAMS` and `FLAG_UTIL_CLAMP_MIN`; same values |
| `GameList.cpp` | `beginFilterChange` and `QSortFilterProxyModel::Direction` not declared: they're new in Qt 6.10 | `GameListFilter::ChangeRowsFilter()` uses them from 6.10 on, and before that changes the member, then calls `invalidateRowsFilter()` (Qt 6.0) |

With those two changes, the whole tree builds: `dolphin-ut`, `dolphin-emu`, `dolphin-emu-nogui` and `dolphin-tool`. The log has 3 warnings, none in `DolphinUT`. qmlcachegen doesn't complain about the missing `Lomiri.*` modules at build time.

## Checked on the phone

The package was unpacked into `/home/droidian/dolphin-dev/` (136 MB, owned by `droidian`). It's a test folder, left in place for the next stages. Programs ran as `droidian` with the Phosh session's environment (stage 0's `/tmp/asuser.sh`).

- **Libraries:** `ldd` finds every library for `dolphin-ut` and `dolphin-emu-nogui`. `dolphin-ut` gets Droidian's GLES Qt Gui, and with it `libGLESv2.so.2`.
- **`dolphin-ut -u ~/dolphin-dev/user`:**
  - Logs `Qt platform 'wayland'`.
  - Applies the port's defaults (`Core.CPUThread`, `Core.EnableSaveStates`, `General.UseGameCovers`).
  - Creates the user folder.
  - Then stops: `QQmlApplicationEngine failed to load component`. `Lomiri.Content`, `Lomiri.Components`, `Lomiri.Components.Popups` and `QtQuick.Window` are "not installed". The last of these is a Qt package (`qml6-module-qtquick-window`) the phone doesn't have yet; the `.deb` will depend on it (stage 8). The `Lomiri` ones are stage 2's.
- **First emulation run:** `dolphin-emu-nogui -p headless`, Need for Speed: Most Wanted (GOWP69, copied to `~/dolphin-dev/games/`), audio off (`-C "Dolphin.DSP.Backend=No Audio Output"`), stopped with SIGINT. Script: `/tmp/nogui-run.sh` on the phone.

  | Backend | Title line | CPU thread | Video thread |
  | --- | --- | --- | --- |
  | Vulkan (system Turnip 26.3.1) | `JITARM64 DC \| Vulkan \| HLE \| Need for Speed: Most Wanted (GOWP69)` | 54 % | 7.6 % |
  | OGL | `JITARM64 DC \| OpenGL ES \| HLE \| Need for Speed: Most Wanted (GOWP69)` | 41 % | 2.4 % |

  Both stopped cleanly on SIGINT, with no crash.
  - The OGL backend found GLES on its own, through the vendor's driver via libhybris, as on UT.
  - Headless runs have no window and no frame pacing, so no speed was read. Speeds come with the game window (stage 4) and the GPU table (stage 5).
  - The GPU read busy at 266 MHz during both runs. Not looked into: headless output differs from a real frame loop.
- **Without `-u`,** the frontend falls back to Dolphin's default user folder (`~/.local/share/dolphin-emu`), because `Storage::UserFolder()` uses the click's `APP_ID`. Stage 3 gives the Linux build its own folder (decision 3).

## The Ubuntu Touch build on this branch

`ut/build.sh` rebuilt the existing `build-ut/dolphin` tree with the same changes: `dolphin-ut frontend platform: ubuntu-touch`, 69 steps, no errors. On its Qt 6.10.2, `ChangeRowsFilter()` takes the `beginFilterChange()` path, as before.

## Exit check

- The binary starts on the phone, and a game boots on both backends headless. Passed.
- The UT build still builds. Passed.

**Next:** stage 2, the QML toolkit.
