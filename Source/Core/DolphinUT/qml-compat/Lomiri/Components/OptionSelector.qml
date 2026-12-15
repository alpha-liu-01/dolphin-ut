// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick

// Lomiri's OptionSelector (stand-in), always expanded: the label, then every option, the selected
// one ticked. delegateClicked(index) after a tap. containerHeight is accepted and not needed: the
// list sizes itself.
Column {
    id: lomiriCompatSelector

    property string text
    property var model: []
    property int selectedIndex: 0
    property real containerHeight
    property bool expanded: true
    property bool multiSelection: false
    readonly property real itemHeight: units.gu(5.5)
    readonly property bool lomiriCompatFillDialog: true

    signal delegateClicked(int index)

    function lomiriCompatText(item) {
        return typeof item === "object" && item !== null ? (item.text || item.name || String(item)) : String(item)
    }

    width: parent ? parent.width : units.gu(30)
    spacing: units.gu(0.5)

    Label {
        width: parent.width
        visible: text !== ""
        text: lomiriCompatSelector.text
        wrapMode: Text.Wrap
    }

    Rectangle {
        width: parent.width
        height: lomiriCompatOptions.height
        radius: units.dp(6)
        color: theme.palette.normal.foreground
        border.color: theme.palette.normal.base
        border.width: units.dp(1)

        Column {
            id: lomiriCompatOptions
            width: parent.width

            Repeater {
                model: lomiriCompatSelector.model

                Item {
                    width: lomiriCompatOptions.width
                    height: lomiriCompatSelector.itemHeight

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: units.dp(1)
                        radius: units.dp(5)
                        color: lomiriCompatTap.pressed ? theme.palette.highlighted.background : "transparent"
                    }
                    Label {
                        anchors {
                            left: parent.left
                            leftMargin: units.gu(1.5)
                            right: lomiriCompatTick.left
                            rightMargin: units.gu(1)
                            verticalCenter: parent.verticalCenter
                        }
                        text: lomiriCompatSelector.lomiriCompatText(modelData)
                        elide: Text.ElideRight
                    }
                    Icon {
                        id: lomiriCompatTick
                        anchors {
                            right: parent.right
                            rightMargin: units.gu(1.5)
                            verticalCenter: parent.verticalCenter
                        }
                        width: units.gu(2)
                        height: width
                        name: "tick"
                        color: theme.palette.normal.activity
                        visible: index === lomiriCompatSelector.selectedIndex
                    }
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: units.dp(1)
                        color: theme.palette.normal.base
                        visible: index < lomiriCompatOptions.children.length - 2
                    }
                    MouseArea {
                        id: lomiriCompatTap
                        anchors.fill: parent
                        onClicked: {
                            lomiriCompatSelector.selectedIndex = index
                            lomiriCompatSelector.delegateClicked(index)
                        }
                    }
                }
            }
        }
    }
}
