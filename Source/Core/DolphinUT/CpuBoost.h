// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <functional>

#include <QString>

#include "Common/Config/Config.h"

// The port's CPU boost (stage 3.0 benchmark, setting in 3.6): Ubuntu Touch has no game mode, and the
// CPU governor kept the big cores at about 1.2 GHz while the emulation threads ran just under its
// boost threshold. A minimum utilization clamp (uclamp_min) on the app's threads makes the scheduler
// clock them up and place them on the big cores; no root is needed. This is a host scheduling hint,
// not a change to the emulated console.
//
// Stage 7: newer Android kernels (6.1 on the OnePlus Ace 5) refuse clamp changes without
// CAP_SYS_NICE, so sched_setattr fails with EPERM on every thread. The threads refused are then
// handed to the port's root helper, io.github.alphaliu01.utdeck.Boost1 (ClampThreads; a phone
// port's system service, started by D-Bus), which sets the same clamp on the caller's own threads
// only. Without the service, those threads stay unboosted.
//
// Linux phones (stage 7 of docs/linux-mobile/roadmap.md): threads that run as background work
// (SCHED_BATCH or SCHED_IDLE, or a nice above 0: Mesa's shader disk cache and trace queues) are
// not boosted. Their clamp is set to 0 instead, as a thread inherits its creator's clamp. Every
// request passes the thread's own nice and priority: older kernels (Droidian's 5.4) check them
// although SCHED_FLAG_KEEP_PARAMS is set, and refused the clamp on Mesa's nice 19 threads.
namespace CpuBoost
{
// 0 off, 512 medium, 1024 maximum (the uclamp scale). Dolphin.ini [UbuntuTouch] CPUBoost; per game
// through the game's settings like any other setting.
extern const Config::Info<int> UT_CPU_BOOST;

struct Result
{
  int direct = 0;      // threads clamped by the app itself
  int background = 0;  // background threads, given no boost
  int service = 0;  // threads refused by the kernel and handed to Boost1
};

// Sets uclamp_min on every thread of the process (new threads inherit it from their creator, but
// threads made before a change do not, so it is applied to all of them). Threads already given
// this value are skipped, so calling it again only reaches new threads. The Boost1 call is
// asynchronous: LOG gets a line when it fails (once per value) or when it first succeeds.
// From the GUI thread.
Result Apply(int util_min, const std::function<void(const QString&)>& log = {});

// Whether the kernel has utilization clamps at all (CONFIG_UCLAMP_TASK, Linux 5.3 and later), so
// the setting can be hidden where it would do nothing (mainline phones' kernels may lack it). Asked
// once, from a short-lived thread of its own. A kernel that refuses the clamp to the app (EPERM,
// for Boost1) has them.
bool Available();
}  // namespace CpuBoost
