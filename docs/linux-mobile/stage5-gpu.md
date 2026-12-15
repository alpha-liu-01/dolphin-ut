# Stage 5: the GPU paths

Stage 5 of `roadmap.md`. Date: 2026-12-15. Phone: the Redmi Note 12 5G on the stone-droidian image, Phosh, as in the earlier stages.

## Goal

Both video backends at their best on Droidian, and the GPU Driver page offering only what works on the running system.

## The drivers on this phone

| Backend | Driver | How Dolphin gets it |
| --- | --- | --- |
| OpenGL ES | The vendor's Adreno GLES 3.2 (V@0530.0) | libhybris' Wayland EGL, as on Ubuntu Touch; Dolphin finds GLES by itself (stage 1) |
| Vulkan | System driver: the stone image's `mesa-vulkan-turnip-kgsl` 26.3.1 `~stone3` | Debian's Khronos loader (`libvulkan1` 1.4.309). Patched like UTDeck's: presents through phoc's `android_wlegl`, and by default draws straight into those buffers (UTDeck's 0012 and 0018) |
| Vulkan | Mesa Turnip (built in): `build-ut/turnip`, the click's, in `lib/turnip` beside the program | Its own Khronos loader, opened by path (`LIBVULKAN_PATH`, stage 7 of the UT port) |
| Vulkan | Driver packages (Android builds) | Not here: they go through the UT port's libhybris Vulkan shim (`ut/vkdriver`). Droidian's libhybris has no Vulkan, and replacing the system's `libvulkan.so.1` with one broke phoc (stone-droidian item 26) |

On stock Droidian there is no system Vulkan at all, so the built-in Turnip is the only Vulkan there.

## Measured

**Script:** `linux/tools/dmeasure.py`, run on the phone. Each run plays a game for 45 s with `--start`, then reports over the steady part (after 15 s of boot and shader compiling):
- the app's own `perf:` lines (frames per second, VI/s, speed), every 5 s;
- the GPU's busy share and mean clock from KGSL (`gpubusy`, `gpuclk`), sampled every 0.5 s;
- each thread's share of a core.

**Setup:**
- The Landscape setting is forced (`-C Dolphin.Android.EmulationOrientation=0`), so every run renders 2400×1080.
- The port's default settings otherwise; the phone unlocked and untouched.
- GPU cycles are busy share × mean clock: KGSL's clock moves with the load, so the share alone doesn't compare runs.

| Game | Driver | fps | VI/s | Speed | GPU busy | Clock | GPU cycles | CPU thread | Video thread |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Need for Speed: Most Wanted (GOWP69) | System Turnip, direct | 32.3 | 50.0 | 100 % | 26.2 % | 420 MHz | 110 | 47 % | 7 % |
| | System Turnip, copy | 32.0 | 50.0 | 100 % | 28.4 % | 407 MHz | 116 | 48 % | 6 % |
| | Built-in Turnip, copy (before 0012) | 32.6 | 50.0 | 100 % | 29.2 % | 408 MHz | 119 | 49 % | 7 % |
| | Built-in Turnip, direct (0012, 0018) | 30.6 | 50.0 | 100 % | 27.2 % | 408 MHz | 111 | 48 % | 7 % |
| | Built-in Turnip, copy (`UTDECK_WLEGL_DIRECT=0`) | 26.3 | 50.0 | 100 % | 27.6 % | 397 MHz | 110 | 48 % | 6 % |
| | OpenGL ES (vendor) | 29.3 | 50.0 | 100 % | 25.7 % | 373 MHz | 96 | 43 % | 9 % |
| The Wind Waker (GZLP01) | System Turnip, direct | 28.8 | 48.6 | 102 % | 47.3 % | 586 MHz | 277 | 41 % | 33 % |
| | System Turnip, copy | 29.9 | 50.0 | 100 % | 49.7 % | 579 MHz | 288 | 43 % | 29 % |
| | Built-in Turnip, copy (before 0012) | 29.8 | 49.9 | 100 % | 48.4 % | 602 MHz | 291 | 45 % | 30 % |
| | Built-in Turnip, direct (0012, 0018) | 29.9 | 50.0 | 100 % | 47.1 % | 596 MHz | 281 | 44 % | 28 % |
| | Built-in Turnip, copy (`UTDECK_WLEGL_DIRECT=0`) | 29.9 | 50.0 | 100 % | 49.0 % | 603 MHz | 295 | 44 % | 29 % |
| | OpenGL ES (vendor) | 29.9 | 49.9 | 100 % | 38.4 % | 564 MHz | 216 | 44 % | 39 % |

**What it shows:**
- **Speed.** Every driver runs both games at full speed: the PAL games' 50 VI/s, at the game's own frame rate. NFS's frame rate varies with the scene (26–33 fps between runs), so its fps column does not separate the drivers.
- **Direct vs copy.** Drawing straight into phoc's buffers is never worse than copying: about 4–5 % fewer GPU cycles in Wind Waker with both Turnips, and equal or slightly less in NFS. As UTDeck measured on its Adreno 750, the gain is the one full-size copy per frame that the direct path saves.
- **OpenGL ES.** The vendor's GLES driver needs the fewest GPU cycles: about a quarter fewer than Vulkan in Wind Waker. In exchange, Dolphin's Video thread spends more CPU (39 % against about 30 %).
- **Single runs.** Each is one 45 s run, so differences under about 5 % are within the noise.

**The system around these numbers.** The stone image has two fixes that stock Droidian lacks (stone-droidian item 24). Stock Droidian's numbers will be capped by the system, not by Dolphin:
- phoc no longer waits for the previous frame's present fence (wlroots `+stone1`);
- the GPU governor's `mod_percent` is at 200.

## Changes

**The built-in Turnip draws straight into the compositor's buffers.**
- `ut/mesa/patches/` gains UTDeck's 0012 ("draw straight into the gralloc buffers", on by default, `UTDECK_WLEGL_DIRECT=0` keeps the copy) and 0018 (the buffers as tall as the driver's layout needs). They are the same files as the stone image's system Turnip.
- Both apply cleanly on top of the click's 0000–0007 at `mesa-26.3.1`, without the X11 patches in between (checked in a scratch worktree of `build-ut/mesa-src`).
- `ut/mesa/build-turnip.sh` lists them, and its `meta.json` description no longer says "built for Ubuntu Touch".
- Rebuilt: `build-ut/turnip`, built 2026-12-15T21:27:22Z, `libvulkan_freedreno.so` SHA256 `3078c80d…`.
- This is the Turnip both the click and the Linux build ship. The click picks it up at its next build.

**The GPU Driver page on Linux** (`GpuDrivers`, `GpuDriversPage.qml`):
- **System driver:** "The system's Vulkan driver: Turnip Adreno (TM) 619, Mesa 26.3.1." (`GpuDrivers::GetSystemDriver`).
  - It is asked once, through `dlopen("libvulkan.so.1")`: a Vulkan 1.1 instance, the first device's name, and the driver's version from Vulkan 1.2's driver properties. The headers are Dolphin's `Externals/Vulkan-Headers`, so nothing new is linked.
  - With no driver it says "This system has no Vulkan driver: Vulkan needs another one".
  - While the built-in Turnip is in use it says only "The system's Vulkan driver", since the loader in the process is then the built-in one.
  - Ubuntu Touch keeps "The phone's own Qualcomm driver."
- **Driver packages** (`GpuDrivers::PackagesSupported`, false on Linux): no "Install Driver…" button and no package text. `main.cpp` doesn't give `Storage` the installer either, so a driver zip in Import Games is skipped as "not a game file".
- **The closing text** on Linux: the built-in Turnip, then "The OpenGL ES video backend always uses the system's own driver; this choice is for Vulkan."

The Ubuntu Touch build still builds.

## Left as they are

- **The low GPU priority switch** (built-in Turnip only). It works the same with phoc: it only sets the Vulkan queue priority that the built-in Turnip passes to KGSL. Not measured here; on Ubuntu Touch it cost NFS about 2 points of speed. The stone image's system Turnip has the same 0001 patch, but the switch is left to the built-in one.
- **`DriverDetails`.** The vendor's Adreno GLES reports `OS_LINUX` here, as on Ubuntu Touch. The entries that would apply change the emulation's shaders, so they are the user's to decide and write. No game showed a GLES problem in these runs.
- **Mainline.** No mainline phone is at hand (decision 6). There the system's Mesa (freedreno, Turnip on msm) is the only choice, and the built-in Turnip hides itself without `/dev/kgsl-3d0`.
- **Packaging the built-in Turnip** for Linux phones (stock Droidian's only Vulkan) belongs to stage 8's `.deb`. The program looks for it in `lib/turnip` beside itself, as in the click.

## Seen on the way, for stage 7

Every run logged "CPU boost 1024 (uclamp_min) on 42 threads, 5 refused by the kernel and handed to the system's boost service", then that `Boost1` doesn't exist here. Stage 0 found uclamp allowed as the user, so 5 threads are refused for another reason (most likely threads that are not the process's own). That is stage 7's question.

## Exit check

- The table above. Passed.
- The GPU Driver page offers only what works here: the system Turnip, named, and the built-in Turnip; no driver packages. Passed.

**Next:** stage 6, input.
