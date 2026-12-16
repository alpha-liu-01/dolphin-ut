// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls.Basic as B

// Lomiri's TextField (stand-in).
B.TextField {
    id: lomiriCompatTextField

    property bool hasClearButton: false
    readonly property bool lomiriCompatFillDialog: true

    // Qt Quick lets a hidden field keep the keyboard focus (LibraryPage's search, once its header is
    // hidden): give it up, so that the on-screen keyboard goes too (docs/linux-mobile/stage6-input.md).
    onVisibleChanged: if (!visible && activeFocus) focus = false

    implicitWidth: units.gu(25)
    implicitHeight: units.gu(4.5)
    font.pixelSize: units.dp(14)
    color: theme.palette.normal.fieldText
    placeholderTextColor: theme.palette.normal.backgroundSecondaryText
    selectionColor: theme.palette.normal.selection
    selectedTextColor: theme.palette.normal.fieldText
    leftPadding: units.gu(1)
    rightPadding: units.gu(1)
    background: Rectangle {
        radius: units.dp(6)
        color: lomiriCompatTextField.readOnly ? "transparent" : theme.palette.normal.field
        border.width: lomiriCompatTextField.activeFocus ? units.dp(2) : units.dp(1)
        border.color: lomiriCompatTextField.activeFocus ? theme.palette.normal.activity : theme.palette.normal.base
    }
}
