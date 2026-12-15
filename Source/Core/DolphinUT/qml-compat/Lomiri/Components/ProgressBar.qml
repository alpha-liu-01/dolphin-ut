// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls.Basic as B

// Lomiri's ProgressBar (stand-in): minimumValue to maximumValue (0 to 1 by default), or indeterminate.
B.ProgressBar {
    id: lomiriCompatProgress

    property real minimumValue: 0
    property real maximumValue: 1.0
    property bool showProgressPercentage: false
    readonly property bool lomiriCompatFillDialog: true

    from: minimumValue
    to: maximumValue
    implicitWidth: units.gu(30)
    implicitHeight: units.dp(6)

    background: Rectangle {
        implicitHeight: lomiriCompatProgress.implicitHeight
        radius: height / 2
        color: theme.palette.normal.base
    }
    contentItem: Item {
        clip: true

        Rectangle {
            visible: !lomiriCompatProgress.indeterminate
            width: lomiriCompatProgress.visualPosition * parent.width
            height: parent.height
            radius: height / 2
            color: theme.palette.normal.activity
        }
        Rectangle {
            id: lomiriCompatRunner
            visible: lomiriCompatProgress.indeterminate
            width: parent.width / 3
            height: parent.height
            radius: height / 2
            color: theme.palette.normal.activity

            XAnimator on x {
                running: lomiriCompatProgress.indeterminate && lomiriCompatProgress.visible
                from: -lomiriCompatRunner.width
                to: lomiriCompatRunner.parent ? lomiriCompatRunner.parent.width : 0
                duration: 1200
                loops: Animation.Infinite
            }
        }
    }
}
