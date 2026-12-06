// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <functional>

#include <QString>

#include "Common/Config/Config.h"

// CPU clock ceilings while a game runs (stage 7), as UTDeck's clock profiles. On a phone like the
// OnePlus Ace 5 the boost (CpuBoost.h) puts the emulation on the biggest core and runs it at that
// core's top clock (3.3 GHz), although Dolphin needs only part of it there: power and heat for
// nothing. Phones whose port offers io.github.alphaliu01.utdeck.Performance1 version 2 (a root
// service: HoldProfile, with each CPU policy's clock table in its Tables property) can hold a
// ceiling on each CPU cluster for as long as Dolphin asks; the boost then runs the emulation at the
// ceiling. The phone's thermal rules stay underneath. The GPU keeps its own governor. A host
// setting, not a change to the emulated console.
//
// The ceilings are given by role, never by phone, as UTDeck's "auto" recipe: the biggest core at a
// share of its top clock (the setting), the next largest cluster at the same clock, the smallest
// cores at half that share and any cluster between them at 37/60 of it. At 60 % on the Ace 5 that is
// UTDeck's recipe: the X4 1939 MHz, cpu2-4 1920, cpu5-6 1075, the A520s 672.
namespace CpuClocks
{
// Dolphin.ini [UbuntuTouch] CPUClocks: 0 full speed (no ceilings), 1 custom (CPUClocksCustom),
// otherwise the biggest core's share of its top clock in percent. Per game like any other setting.
extern const Config::Info<int> UT_CPU_CLOCKS;
extern const Config::Info<int> UT_CPU_CLOCKS_CUSTOM;

// Whether the phone offers the service (its D-Bus name can be started). Checked once.
bool Available();
// The share asked for by the settings now (0: full speed).
int Percent();
// Holds the ceilings for PERCENT (0 releases them), asynchronously; LOG gets a line for what was
// set or why not. Repeated calls with the same value do nothing. From the GUI thread.
void Apply(int percent, const std::function<void(const QString&)>& log);
}  // namespace CpuClocks
