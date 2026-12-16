# Stage 8: packaging

Stage 8 of `roadmap.md`. Date: 2026-12-15. Phone: the Redmi Note 12 5G on the stone-droidian image, Phosh, as in the earlier stages.

## Goal

An installable app for Debian-based mobile systems: a `.deb` first, Flatpak later (decision 5).

## Building it

```
linux/package-deb.sh             # linux/build.sh --release, then the package
linux/package-deb.sh --no-build  # package the release build as it is
```

- **Output:** `build-linux/dolphin-mobile_<version>_arm64.deb`.
- **Where it runs:** in the `dolphin-linux-cross` container, like the build. The Dockerfile gains a last layer with `dpkg-dev`, for `dpkg-shlibdeps`; as a layer of its own, adding it kept the cached layers above.
- **What goes in:**
  - the release build (`-DDOLPHIN_UT_DEV_TOOLS=OFF`), stripped: 31 MB to 26 MB;
  - Dolphin's `Data/Sys`;
  - the built-in Turnip from `build-ut/turnip`, the same files as the click's. The script stops if it's missing: `ut/mesa/build-turnip.sh` makes it.
- **Version:** Dolphin's own, from the build's `scmrev.h` (`git describe`): `2609-289` becomes `2609.289`, and a build from a tree with uncommitted changes gets `+dirty`.
- **Maintainer:** `$DEBFULLNAME <$DEBEMAIL>` if set, otherwise git's `user.name` and `user.email` at build time. Nothing personal is written into the repository.

A binary package assembled by a script, not a `debian/` source package built by `dpkg-buildpackage` as the roadmap's step 1 put it. The program is cross-built with Dolphin's bundled Externals in the container, which a Debian source build would have to redo from scratch. `linux/debian/` holds the control template (`control.in`) and the `copyright` file.

## The package

| Path | What |
| --- | --- |
| `/usr/bin/dolphin-mobile` | A link to the program |
| `/usr/lib/dolphin-mobile/dolphin-mobile` | The program (`dolphin-ut`, renamed) |
| `/usr/lib/dolphin-mobile/Sys` | A link to `/usr/share/dolphin-mobile/Sys`. Dolphin takes `Sys/` beside the program before its compiled-in path (`FileUtil.cpp`), and the link keeps the data in `/usr/share` |
| `/usr/lib/dolphin-mobile/lib/turnip/` | The built-in Turnip, its Khronos loader, `icd.json`, `meta.json`, `BUILD-INFO` and licenses, where `GpuDrivers.cpp` looks (`lib/turnip` beside the program, as in the click) |
| `/usr/share/applications/io.github.alphaliu01.dolphin-mobile.desktop` | `linux/data/`, from stage 3 |
| `/usr/share/icons/hicolor/scalable/apps/io.github.alphaliu01.dolphin-mobile.svg` | Upstream's `Data/dolphin-emu.svg` |
| `/usr/share/metainfo/io.github.alphaliu01.dolphin-mobile.metainfo.xml` | New: AppStream metadata, with touch and gamepad controls and a display of at least 360 px for mobile software centers |
| `/usr/share/doc/dolphin-mobile/` | `copyright` (DEP-5: Dolphin GPL-2.0-or-later, Mesa MIT, the Vulkan loader Apache-2.0), Dolphin's `COPYING` and `LICENSES/` |

The Lomiri stand-in needs no files: it's compiled into the program (`qrc:/lomiri-compat`, stage 2).

**Dependencies:**
- **The libraries the program and the built-in Turnip link to,** from `dpkg-shlibdeps`: the Qt 6 libraries, ALSA, PulseAudio, BlueZ, evdev, udev, EGL, Wayland, X11, xkbcommon, zstd, zlib, and the C and C++ runtimes. Qt Gui comes out as `libqt6gui6 (>= 6.4.0)`; Droidian's GLES build `libqt6gui6-gles` provides `libqt6gui6 (= 6.8.2+dfsg-9)`, so either variant satisfies it.
- **What Qt loads at run time,** listed by hand:
  - `qt6-wayland`: the Wayland platform, its EGL integration and xdg-shell;
  - the QML modules the pages import: QtQuick, QtQuick.Controls (Basic), QtQuick.Templates, QtQuick.Window, QtQuick.Dialogs, QtCore, Qt.labs.folderlistmodel.
- **How that list was found:** every `import` in `qml/` and `qml-compat/`, and a running instance's memory maps (library, a game and the Settings) mapped to packages with `dpkg -S`.
- **Recommends:** `feedbackd` (rumble, stage 3).
- **No Qt private ABI.** The program uses Qt's QPA headers for the game window's Wayland objects, but imports no `Qt_6_PRIVATE_API` symbol, so no `qt6-base-private-abi` dependency is needed.

## Checked

- **Validation,** in a stock Debian trixie container: `desktop-file-validate` passes; `appstreamcli validate --pedantic` passes, with one pedantic note: no release history.
- **A clean system, simulated:**
  - **Setup:** a stock Debian trixie container (amd64, with arm64 added as a foreign architecture), running `apt-get install -s` on the `.deb`.
  - **Result:** every dependency resolves, with 353 packages to install (33 of them Qt and QML) and nothing removed.
  - **Why a simulation:** this PC has no arm64 emulation registered, and adding it would change the host. A minimal Debian is a stricter test than a Phosh image, which already has most of these packages.
- **The phone:**
  - **Simulation first:** only `dolphin-mobile` itself, with nothing else installed, upgraded or removed. The phone already had the QML modules from stage 2.
  - **The install:** clean; `dpkg --audit` reports nothing, and the desktop and icon triggers ran.
- **The packaged program,** started as `/usr/bin/dolphin-mobile -u /tmp/pkgtest` (a fresh user folder):
  - it ran from `/usr/lib/dolphin-mobile/dolphin-mobile`;
  - the port's defaults were applied in the new folder, the stand-in loaded from `qrc:/lomiri-compat`, and the library window drew, without a title bar;
  - it read `/usr/share/dolphin-mobile/Sys/wiitdb-en.txt` as it started, the access time matching the start to the millisecond. The release build doesn't log its Sys folder.
- **The single-instance guard across builds:** launching through the desktop file (`gio launch`, as the app grid does) while the user's test build was running brought that one to the front instead. Both share the app id.
- **The test launcher** from stage 3 (`~/.local/share/applications/io.github.alphaliu01.dolphin-mobile.desktop`, "Dolphin (test build)") had the package's desktop id and hid its entry. It is renamed `io.github.alphaliu01.dolphin-mobile-dev.desktop`, so the grid shows both.
- The Ubuntu Touch build is untouched: nothing outside `linux/` changed.

## User checks

1. **The app grid:** close the running test build, then start "Dolphin" (not "Dolphin (test build)") from Phosh's app grid. The library opens with your games and settings: both builds use `~/.local/share/dolphin-mobile`.
2. **A game** from the packaged app, with the Vulkan backend.
3. **The built-in Turnip:** Settings → Graphics → GPU Driver lists "Mesa Turnip (built in)". Choosing it and restarting runs a game with it.

## Not done here

- **A fresh Droidian image** (the roadmap's exit check). The phone is the user's, with the stage 2 QML modules already installed. The clean-system simulation above covers the dependencies on plain Debian, but not Droidian's own archive.
- **Flatpak** (step 3): later, as decision 5 says.
- **Release history** in the AppStream file. It would need a version and date per release; for a published release.

## Exit check

The `.deb` installs on Droidian, and the packaged program starts and reads its own `Sys` and stand-in. Starting it from Phosh's app grid is the user's check 1.

**Next:** stage 9, mainline devices.
