// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls.Basic as B

// Lomiri's ActivityIndicator (stand-in): a spinner while running.
B.BusyIndicator {
    implicitWidth: units.gu(4)
    implicitHeight: units.gu(4)
    visible: running
    palette.dark: theme.palette.normal.activity
}
