// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick

// Lomiri's Sections (stand-in): a row of tabs from a list of names; selectedIndex is the chosen one.
Item {
    id: lomiriCompatSections

    property var model: []
    property int selectedIndex: 0
    property list<QtObject> actions

    implicitWidth: lomiriCompatTabs.width
    implicitHeight: units.gu(4.5)
    width: implicitWidth
    height: implicitHeight

    Row {
        id: lomiriCompatTabs

        height: parent.height

        Repeater {
            model: lomiriCompatSections.model

            Item {
                width: lomiriCompatTabLabel.implicitWidth + units.gu(3)
                height: lomiriCompatTabs.height

                Label {
                    id: lomiriCompatTabLabel
                    anchors.centerIn: parent
                    text: typeof modelData === "string" ? modelData : (modelData.text || "")
                    font.bold: index === lomiriCompatSections.selectedIndex
                    color: index === lomiriCompatSections.selectedIndex
                           ? theme.palette.normal.backgroundText : theme.palette.normal.backgroundSecondaryText
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width - units.gu(1)
                    height: units.dp(3)
                    radius: height / 2
                    color: theme.palette.normal.activity
                    visible: index === lomiriCompatSections.selectedIndex
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: lomiriCompatSections.selectedIndex = index
                }
            }
        }
    }
}
