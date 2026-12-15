// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick

// The leadingActionBar and trailingActionBar of a PageHeader (stand-in): the actions, and how many
// get a button before the rest go into an overflow menu.
QtObject {
    property list<QtObject> actions
    property int numberOfSlots: 3
}
