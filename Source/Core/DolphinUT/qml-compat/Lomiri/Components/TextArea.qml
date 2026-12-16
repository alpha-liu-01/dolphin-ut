// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls.Basic as B

// Lomiri's TextArea (stand-in): multi-line text that scrolls inside a given height, or with
// autoSize grows with its text up to maximumLineCount lines (0: no limit).
B.ScrollView {
    id: lomiriCompatTextArea

    property alias text: lomiriCompatArea.text
    property alias readOnly: lomiriCompatArea.readOnly
    property alias textFormat: lomiriCompatArea.textFormat
    property alias inputMethodHints: lomiriCompatArea.inputMethodHints
    property alias placeholderText: lomiriCompatArea.placeholderText
    property alias wrapMode: lomiriCompatArea.wrapMode
    property alias cursorPosition: lomiriCompatArea.cursorPosition
    property alias lineCount: lomiriCompatArea.lineCount
    property bool autoSize: false
    property int maximumLineCount: 5
    readonly property bool lomiriCompatFillDialog: true

    function selectAll() { lomiriCompatArea.selectAll() }
    function copy() { lomiriCompatArea.copy() }

    readonly property real lomiriCompatLineHeight: lomiriCompatMetrics.height
    implicitWidth: units.gu(30)
    implicitHeight: autoSize
                    ? (maximumLineCount > 0
                       ? Math.min(lomiriCompatArea.implicitHeight,
                                  maximumLineCount * lomiriCompatLineHeight + lomiriCompatArea.topPadding + lomiriCompatArea.bottomPadding)
                       : lomiriCompatArea.implicitHeight)
                    : units.gu(12)
    font.pixelSize: units.dp(14)
    B.ScrollBar.horizontal.policy: B.ScrollBar.AlwaysOff

    FontMetrics {
        id: lomiriCompatMetrics
        font: lomiriCompatArea.font
    }

    B.TextArea {
        id: lomiriCompatArea

        wrapMode: TextEdit.Wrap
        // As TextField.qml: hidden, it gives up the keyboard focus (and with it the on-screen keyboard).
        onVisibleChanged: if (!visible && activeFocus) focus = false
        color: theme.palette.normal.fieldText
        placeholderTextColor: theme.palette.normal.backgroundSecondaryText
        selectionColor: theme.palette.normal.selection
        selectedTextColor: theme.palette.normal.fieldText
        padding: units.gu(1)
        background: Rectangle {
            radius: units.dp(6)
            color: lomiriCompatArea.readOnly ? "transparent" : theme.palette.normal.field
            border.width: lomiriCompatArea.activeFocus ? units.dp(2) : units.dp(1)
            border.color: lomiriCompatArea.activeFocus ? theme.palette.normal.activity : theme.palette.normal.base
        }
    }
}
