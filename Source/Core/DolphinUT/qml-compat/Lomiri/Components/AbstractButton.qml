// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls.Basic as B

// Lomiri's AbstractButton (stand-in): a plain clickable item; its children are its look.
B.AbstractButton {
    property string iconName

    focusPolicy: Qt.NoFocus
    padding: 0
    background: null
}
