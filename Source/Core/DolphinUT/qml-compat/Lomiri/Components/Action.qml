// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick

// Lomiri's Action (stand-in, LomiriCompat.h): a command for the header's action bars and the list
// items' swipe actions.
QtObject {
    property string text
    property string iconName
    property url iconSource
    property bool enabled: true
    property bool visible: true
    property var parameter

    signal triggered(var value)

    function trigger(value) {
        if (enabled)
            triggered(value)
    }
}
