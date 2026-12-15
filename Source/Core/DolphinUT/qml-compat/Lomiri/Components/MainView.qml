// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick

// Lomiri's MainView (stand-in): the app's root item.
Item {
    property string applicationName
    property bool anchorToKeyboard: false
    property color backgroundColor: theme.palette.normal.background
}
