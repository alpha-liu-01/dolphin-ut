// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls.Basic as B

// Lomiri's Slider (stand-in): minimumValue to maximumValue; with live: false the value changes when
// the finger lifts. While pressed, a bubble shows formatValue(value) (pages override it).
B.Slider {
    id: lomiriCompatSlider

    property real minimumValue: 0
    property real maximumValue: 100
    readonly property bool lomiriCompatFillDialog: true

    function formatValue(v) {
        return v.toFixed(1)
    }

    from: minimumValue
    to: maximumValue
    focusPolicy: Qt.NoFocus
    implicitHeight: units.gu(5)
    implicitWidth: units.gu(30)

    background: Rectangle {
        x: lomiriCompatSlider.leftPadding
        y: lomiriCompatSlider.topPadding + (lomiriCompatSlider.availableHeight - height) / 2
        width: lomiriCompatSlider.availableWidth
        height: units.dp(4)
        radius: height / 2
        color: theme.palette.normal.base

        Rectangle {
            width: lomiriCompatSlider.visualPosition * parent.width
            height: parent.height
            radius: height / 2
            color: theme.palette.normal.activity
        }
    }
    handle: Rectangle {
        x: lomiriCompatSlider.leftPadding + lomiriCompatSlider.visualPosition * (lomiriCompatSlider.availableWidth - width)
        y: lomiriCompatSlider.topPadding + (lomiriCompatSlider.availableHeight - height) / 2
        width: units.gu(2.5)
        height: width
        radius: width / 2
        color: "#ffffff"
        border.color: theme.palette.normal.activity
        border.width: units.dp(2)

        Rectangle {
            visible: lomiriCompatSlider.pressed
            anchors.bottom: parent.top
            anchors.bottomMargin: units.gu(1)
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.max(units.gu(5), bubble.implicitWidth + units.gu(2))
            height: units.gu(3.5)
            radius: units.dp(6)
            color: theme.palette.normal.overlay
            border.color: theme.palette.normal.base

            Label {
                id: bubble
                anchors.centerIn: parent
                color: theme.palette.normal.overlayText
                // The value under the finger, which with live: false is not "value" yet.
                text: lomiriCompatSlider.formatValue(lomiriCompatSlider.valueAt(lomiriCompatSlider.position))
            }
        }
    }
}
