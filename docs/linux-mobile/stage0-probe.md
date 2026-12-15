# Stage 0: probing the Droidian phone

Stage 0 of `roadmap.md`. Date: 2026-12-15.

**Phone:** the Redmi Note 12 5G on the stone-droidian image ("Droidian 101", kernel `#23`), Phosh on phoc, reached over the USB gadget with stone-droidian's `tools/phone`.

**What was changed on it:** nothing. Programs ran as the default user `droidian` with the Phosh session's environment (`/tmp/asuser.sh`, taken from `phosh`'s `/proc/<pid>/environ`). Two of them were test programs, built and run in `/tmp` and removed afterwards. No package was installed.

## Results

| Question | Answer | Consequence |
| --- | --- | --- |
| Qt 6 | **6.8.2.** Droidian ships a **GLES build** of Qt Gui (`libqt6gui6-gles` 6.8.2+dfsg-9+droidian0), with Debian's Qt Quick, Wayland and the rest. | Stage 1 builds against 6.8.2, not the UT build's 6.10.2 |
| Qt Quick on libhybris | A `QOpenGLWindow` test (Qt's own EGL and Wayland path, the one Qt Quick's GLES renderer uses): `platform wayland`, a GLES 3.2 context on `Adreno (TM) 619`, `devicePixelRatio` 3.00, **117 fps** for 2.7 s | Roadmap risk 1 is gone |
| `Lomiri.Components` for Qt 6 | Not in the archive (no `qml6-module-lomiri-components`; only the Qt 5 toolkit). The archive has the Qt 6 `Lomiri.Content` (2.1.0), Lomiri's extras and action modules, Qt Quick Controls 6.8.2 and Kirigami 6.13. No `qml6-module-*` is installed now. | Decision 1 (the compatibility module) stands. The `.deb` depends on Qt Quick Controls and the other QML modules |
| Session environment | `QT_QPA_PLATFORM=wayland`, `QT_IM_MODULE=textinputv3`, `QT_QPA_PLATFORMTHEME=gnome`, `QT_STYLE_OVERRIDE=adwaita`, `QT_WAYLAND_DISABLE_WINDOWDECORATION=1`, `EGL_PLATFORM=wayland`, `HYBRIS_LD_LIBRARY_PATH=/system/lib64:/apex/com.android.vndk.v34/lib64:/vendor/lib64/hw`, `LD_PRELOAD=libtls-padding.so:libgtk6216workaround.so:libglesshadercache.so`. The same values are in the systemd user manager, so apps started from Phosh get them. | The app needn't set any of them. `libgtk6216workaround.so` hides a GL extension from epoxy (stone-droidian item 27); Dolphin doesn't use epoxy |
| EGL | `eglinfo -p wayland`: "Android META-EGL" 1.5, client API `OpenGL_ES` only, OpenGL ES 3.2 V@0530.0 | Dolphin's OGL backend in GLES mode, as on UT |
| Vulkan | `vulkaninfo`: "Turnip Adreno (TM) 619", Vulkan 1.3.363, Mesa 26.3.1 (stone image's `mesa-vulkan-turnip-kgsl` `~stone3`; Debian's loader `libvulkan1` 1.4.309) | Stock Droidian has none; there the built-in Turnip is the only Vulkan |
| Scale | `org.gnome.Mutter.DisplayConfig`: `HWCOMPOSER-1` 1080×2400 at 120 Hz, logical monitor scale **3.0**, transform 0 (portrait). Qt reports the screen as 360×800 | The game surface must render at 1080×2400 physical (stage 4) |
| Wayland globals | `zwp_idle_inhibit_manager_v1`, `wp_fractional_scale_manager_v1`, `wp_viewporter`, `zwp_text_input_manager_v3`, `zwp_input_method_manager_v2`, `wp_presentation`, `zwp_pointer_constraints_v1`, `zwp_relative_pointer_manager_v1`, `xdg_activation_v1`, `android_wlegl` 2, `zxdg_decoration_manager_v1`. **No** `zwp_linux_dmabuf_v1`, no `wp_linux_drm_syncobj` | Idle inhibit for "keep the display on". Turnip presents through `android_wlegl` |
| Haptics | feedbackd 0.8.1 on the session bus: `org.sigxcpu.Feedback.Haptic.Vibrate(s app_id, a(du) pattern) → b`, next to `TriggerFeedback` | Rumble through `Vibrate` with one (amplitude, ms) step |
| Power profiles | `org.freedesktop.UPower.PowerProfiles` (version "0.9.7") is **served by mobile-power-saver itself** (`/usr/sbin/mobile-power-saver`), not power-profiles-daemon. Profiles: power-saver, balanced, performance (driver "multiple"); active "balanced". `HoldProfile(sss) → u`, `ReleaseProfile(u)` | Stage 7: a hold goes to mps. Its strings name `scaling_governor`, devfreq, `/proc/sys/kernel/sched_boost` and `sched_min_task_util_for_boost`, so what "performance" does must be measured |
| CPU | `policy0` (cpu0–5) 576–1804.8 MHz and `policy6` (cpu6–7) 691.2–2016 MHz, both `schedutil`. `/proc/sys/kernel/sched_boost` is 1 (written by mps) | — |
| uclamp as the user | `sched_setattr` with `SCHED_FLAG_UTIL_CLAMP_MIN` 1024 as uid 32011: **succeeds**, read back 1024. `CONFIG_UCLAMP_TASK=y`, `CONFIG_UCLAMP_TASK_GROUP=y` | The CPU boost works directly here, as on UT; no `Boost1` needed |
| cpusets | Apps run in `user.slice` on cpus 0–7. mps' `android-cpuset` makes Android's cpusets under `/dev/cpuset` for the container only | Nothing restricts Dolphin's threads |
| Portals | `xdg-desktop-portal` with Phosh's, phrosh's and GTK's backends: FileChooser, Inhibit, OpenURI, Settings, Notification, **GameMode** (no `gamemoded` installed), PowerProfileMonitor and others. `org.freedesktop.ScreenSaver` and `org.gnome.SessionManager` are on the session bus | File import through the FileChooser portal |
| Sensors | sensorfwd (`com.nokia.SensorService`, sensorfw 0.15.3 `+stone1`) as the user, with the UT port's `ut/phone-debug/sensor-probe.py` unchanged: the accelerometer at about 109 Hz and the gyroscope at 20 Hz (default interval), 24-byte `TimedXyzData` samples, the same D-Bus and socket protocol | `PhoneSensors` should work unchanged (stage 6) |
| Input | The user is in `input` (995), `android_input` (1004), `video`, `render` and `audio`. Every `event*` node is `root:android_input 0660` (`/etc/udev/rules.d/70-droidian.rules`, `KERNEL=="event[0-9]*"`). `CONFIG_TMPFS_POSIX_ACL` is not set. No gamepad was connected | A gamepad's node should be readable without `uaccess`; check with a real one (stage 6). `/dev/uinput` is `uhid:android_uhid` and `/dev/uhid` `root:android_uhid`; the user is in neither, and Dolphin needs neither |
| GPU node | `/dev/kgsl-3d0` `system:system 0666` | The built-in Turnip can open it |
| Cutout | `/usr/lib/droidian/device/phosh-notch/halium.json` exists (stone-droidian item 24) | Readable by the app if the overlay should avoid the camera hole |

## Notes

- **Running the test programs as the user.** The scripts ran through `setpriv` with the session's environment taken from the running `phosh` process. A program started this way behaves as one started from Phosh's app grid, apart from its systemd scope.
- **The "library not found" lines.** In the Qt test, libhybris logged `libGLESv2_adreno.so`, `eglSubDriverAndroid.so` and `libadreno_app_profiles.so` "not found". The context, the renderer and 117 fps show the vendor's GLES loaded all the same; these are optional lookups along `HYBRIS_LD_LIBRARY_PATH`. Not traced further.
- **mobile-power-saver** owns the power profile name (above). With the screen off, it also freezes apps' cgroups (stone-droidian item 16). Stage 3's pause on lock is still needed.

## The roadmap after stage 0

- **Risk 1** (Qt Quick on GLES-only EGL) is closed.
- **Stage 1:** Qt 6.8.2.
- **Stage 3:** idle inhibit, the FileChooser portal and feedbackd's `Vibrate` are all available.
- **Stage 6:** sensorfwd works for motion on Droidian, and gamepads should be readable.
- **Stage 7:** uclamp works directly; the performance profile is mps' and needs measuring.

The roadmap's tables are corrected to match.
