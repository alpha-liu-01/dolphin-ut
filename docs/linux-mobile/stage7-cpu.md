# Stage 7: CPU performance

Stage 7 of `roadmap.md`. Date: 2026-12-15. Phone: the Redmi Note 12 5G on the stone-droidian image, Phosh, as in the earlier stages.

## Goal

The CPU boost works without UTDeck's services.

## The 5 refused threads

**Seen since stage 5:** every game logged "CPU boost 1024 (uclamp_min) on 42 threads, 5 refused by the kernel and handed to the system's boost service", followed by the failure of `io.github.alphaliu01.utdeck.Boost1`, which doesn't exist here.

**Found** (`linux/tools/threads.py`, a probe that reads each thread's scheduling with `sched_getattr` and tries the same `sched_setattr` as `CpuBoost`):
- The 5 aren't Dolphin's threads. They are Mesa's: `dolphin:disk$0`–`3` (the shader disk cache) and `traceq0` (a trace queue).
- Mesa runs them as background work: `SCHED_BATCH` at nice 19.
- `CpuBoost` asked for the clamp with `SCHED_FLAG_KEEP_POLICY | SCHED_FLAG_KEEP_PARAMS` and a nice of 0 in the request. This 5.4 kernel checks that nice although `KEEP_PARAMS` is set, so it read the request as raising the thread from nice 19 to 0, which needs `CAP_SYS_NICE`: EPERM.
- Shown with a test process at nice 19 and `SCHED_BATCH`: the clamp with nice 0 in the request fails with EPERM; with its own nice 19 it succeeds (`uclamp_min` 1024 read back).

**Change** (`CpuBoost.cpp`; shared with Ubuntu Touch):
- Each thread's scheduling is read first, and every request carries the thread's own nice and priority. Older kernels then see no change to them.
- **Background threads** (`SCHED_BATCH` or `SCHED_IDLE`, or nice above 0) get no boost: their `uclamp_min` is set to 0. A boost of 1024 would put Mesa's disk-cache writes on the big cores at full clock, against Mesa's intent and for nothing in the game. They are set to 0 rather than skipped, because a thread inherits its creator's clamp, so one started after the boost would arrive at 1024. They are never handed to `Boost1`.
- The App Log line: "CPU boost 1024 (uclamp_min) on 43 threads, 2 background threads left at 0".

**Checked** (Need for Speed, 20 s in): every thread at 1024 except Mesa's two `SCHED_BATCH` threads, at 0 (the shader cache was warm, so only 2 this time; 5 in the measuring runs). No `Boost1` call.

## Kernels without uclamp

Step 1 of the roadmap: mainline kernels may be built without `CONFIG_UCLAMP_TASK`.
- **`CpuBoost::Available()`** tries the clamp once, from a short-lived thread of its own, so no real thread is touched. It counts as unavailable on `EOPNOTSUPP` (built without uclamp), `EINVAL` (older than 5.3: the flags don't exist) or `ENOSYS`. EPERM still counts as available: on the newer Android kernels of Ubuntu Touch ports, `Boost1` sets the clamp.
- **Where it's unavailable:** the CPU Boost setting is hidden (`visibleIf Virtual.CPU_BOOST_AVAILABLE`, as CPU Clocks is hidden without its service), and the game asks for no boost.
- The roadmap planned a note on the boost page instead. Hiding it is what CPU Clocks already does when it can't work, so the two match.
- This phone's kernel has uclamp, so only the "available" side was run. A mainline kernel without it is for stage 9's device.

## The power profile

**Step 2 planned** `HoldProfile("performance", …)` while a game runs. That is not done, for three reasons found here:
- **mobile-power-saver doesn't implement holds.** On Droidian it serves `org.freedesktop.UPower.PowerProfiles` (stage 0). Its `HoldProfile` returns cookie 0 and logs "HoldProfile is not implemented...", with the comment "We do not want application to change power profile, on mobile devices, it does not looks like a good idea."
- **On Droidian, the profile changes nothing.** Setting `ActiveProfile` (what Phosh's switch does) only stores the value. The governors change only through mps' own `Set("power-saving-mode", …)`, and nothing in this mps version sends it. The governors stayed `schedutil` and `msm-adreno-tz` with "performance" set. A finding for stone-droidian, not for Dolphin.
- **What the profile would do, measured, hurts GPU-bound games.** Its handler sets the `performance` governor on every cpufreq policy and on devfreq. Written by hand for the measurement below: the CPUs go to their top clock, but the GPU (KGSL's devfreq) stays at its *lowest*, 266 MHz. Super Mario Galaxy dropped from 125 % to 85 % of full speed.
- On mainline phones, power-profiles-daemon has no CPU driver for ARM phones (its drivers are ACPI's platform profile and the Intel and AMD P-state drivers), so there is no performance profile to hold there either.

## CPU Clocks

Step 3: `CpuClocks::Available()` is true only where the system bus can start UTDeck's `Performance1` service. On Droidian it can't, so the setting is hidden. Seen on the phone: the General settings page shows CPU Boost and no CPU Clocks.

## Measured

**Script:** `linux/tools/dmeasure.py`, as in stage 5. It now also samples each CPU cluster's clock (`scaling_cur_freq` of `policy0`, cpu0–5 up to 1804.8 MHz, and `policy6`, cpu6–7 up to 2016 MHz) every 0.5 s.

**Setup:**
- The built-in Turnip, the Landscape setting forced, the test user folder.
- The boost given with `-C Dolphin.UbuntuTouch.CPUBoost=0` or `1024`.
- "Performance governors": `performance` written to both cpufreq policies and to KGSL's devfreq as root, restored to `schedutil` and `msm-adreno-tz` after each run (what mps' performance profile would set; see above).
- On USB power: the battery reads Full, so power draw can't be measured.

**At the normal speed limit,** both games run at full speed in every case, with the boost off as well:

| Game | Boost | fps | Speed | GPU busy | Big cores | Little cores |
| --- | --- | --- | --- | --- | --- | --- |
| Need for Speed: Most Wanted (GOWP69) | Off | 32.1 | 100 % | 27.1 % at 441 MHz | 1491 MHz | 576 MHz |
| | Maximum | 32.8 | 100 % | 25.9 % at 427 MHz | 1737 MHz | 596 MHz |
| Super Mario Galaxy (RMGE01) | Off | 60.0 | 100 % | 48.5 % at 668 MHz | 1337 MHz | 657 MHz |
| | Maximum | 59.3 | 100 % | 47.4 % at 660 MHz | 1870 MHz | 725 MHz |

**With the speed limit off** (`-C Dolphin.Core.EmulationSpeed=0 -C GFX.Hardware.VSync=False`), showing the headroom:

| Game | Case | fps | Speed | GPU busy | Big cores | Little cores | CPU thread |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Need for Speed | Boost off | 47.6 | 184 % | 39.0 % at 432 MHz | 2016 MHz | 590 MHz | 99 % |
| | Boost Maximum | 47.9 | 186 % | 38.9 % at 426 MHz | 2016 MHz | 618 MHz | 99 % |
| | Maximum + performance governors | 49.2 | 188 % | 44.2 % at 266 MHz | 2016 MHz | 1804 MHz | 99 % |
| Super Mario Galaxy | Boost off | 71.1 | 120 % | 66.7 % at 700 MHz | 1915 MHz | 831 MHz | 51 % |
| | Boost Maximum | 74.9 | 125 % | 69.6 % at 700 MHz | 2007 MHz | 1152 MHz | 51 % |
| | Maximum + performance governors | 50.3 | 85 % | 59.1 % at 266 MHz | 2016 MHz | 1804 MHz | 29 % |

**What it shows:**
- **The boost matters little on Droidian.** mobile-power-saver writes `sched_boost=1` system-wide (stage 0), and with it `schedutil` already takes a busy big core to its top clock: 2016 MHz in Need for Speed with the boost off. On Ubuntu Touch, on this same phone, the governor had held the big cores near 1.2 GHz (the port's stage 3.0); that is where "Maximum doubled the speed" was measured.
- **Gains:** Need for Speed, bound by its CPU thread on one big core, gains about 1 %. Super Mario Galaxy, where the CPU and Video threads share the big cores, gains about 4 %, mostly from the little cores clocking up for the other threads.
- **At the normal speed limit** the boost only raises the clocks (the big cores 1491 → 1737 MHz in Need for Speed, 1337 → 1870 MHz in Galaxy): more power for the same frames, as neither game is short of time.
- **The performance governors** cost Galaxy a third of its speed through the GPU's clock (above).
- Each row is one 45 s run, so differences under about 5 % are within the noise.

**Left as it is:** the default stays Maximum. A game that is short of CPU time gains from it, and the setting is the user's to lower. Its description ("Maximum doubled the speed of demanding games in testing") was measured on Ubuntu Touch and is shared by both platforms. Whether to word it differently on Linux is the user's call.

## Tools

`linux/tools/threads.py PID [VALUE]`, run on the phone as the app's user: each thread's policy, nice and `uclamp_min`, and, with VALUE, the result of `CpuBoost`'s clamp request.

## Exit check

- The boost's App Log line shows every thread clamped on Droidian: "on 43 threads, 2 background threads left at 0", no thread refused. Passed.
- The measurement tables above. Passed.

The Ubuntu Touch build still builds. There the change means Mesa's background threads aren't handed to `Boost1` any more.

**Next:** stage 8, packaging.
