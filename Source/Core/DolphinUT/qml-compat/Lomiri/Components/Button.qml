// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls.Basic as B

// Lomiri's Button (stand-in): a filled button in "color" (the theme's base colour, or positive or
// negative for the main action), with the text in a readable colour on it.
B.Button {
    id: lomiriCompatButton

    property color color: theme.palette.normal.base
    property color strokeColor: "transparent"
    property string iconName
    readonly property bool lomiriCompatFillDialog: true

    implicitHeight: units.gu(4.5)
    implicitWidth: Math.max(units.gu(10), contentItem.implicitWidth + leftPadding + rightPadding)
    leftPadding: units.gu(1.5)
    rightPadding: units.gu(1.5)
    focusPolicy: Qt.NoFocus
    font.pixelSize: units.dp(14)

    contentItem: Text {
        text: lomiriCompatButton.text
        font: lomiriCompatButton.font
        color: theme.contrastText(lomiriCompatButton.color)
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    background: Rectangle {
        radius: units.dp(6)
        color: lomiriCompatButton.pressed ? Qt.darker(lomiriCompatButton.color, 1.15) : lomiriCompatButton.color
        border.color: lomiriCompatButton.strokeColor
        border.width: lomiriCompatButton.strokeColor.a > 0 ? units.dp(1) : 0
    }
    opacity: enabled ? 1 : 0.5
}
