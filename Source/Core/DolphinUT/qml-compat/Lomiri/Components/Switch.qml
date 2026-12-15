// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls.Basic as B

// Lomiri's Switch (stand-in): on/off, clicked after the change as Lomiri's.
B.Switch {
    id: lomiriCompatSwitch

    padding: 0
    text: ""
    focusPolicy: Qt.NoFocus
    implicitWidth: units.gu(6)
    implicitHeight: units.gu(3.5)
    opacity: enabled ? 1 : 0.5

    indicator: Rectangle {
        x: lomiriCompatSwitch.leftPadding
        y: (lomiriCompatSwitch.height - height) / 2
        width: units.gu(6)
        height: units.gu(3.25)
        radius: height / 2
        color: lomiriCompatSwitch.checked ? theme.palette.normal.positive : theme.palette.normal.base

        Rectangle {
            width: parent.height - units.dp(6)
            height: width
            radius: width / 2
            y: units.dp(3)
            x: lomiriCompatSwitch.checked ? parent.width - width - units.dp(3) : units.dp(3)
            color: "#ffffff"
            Behavior on x { NumberAnimation { duration: 120 } }
        }
    }
    contentItem: Item {}
}
