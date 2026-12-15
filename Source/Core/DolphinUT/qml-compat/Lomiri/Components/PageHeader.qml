// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls.Basic as B

// Lomiri's PageHeader (stand-in): leading actions (or Back when the page is not the first on its
// stack), the title and subtitle or a "contents" item in their place, trailing actions with the
// ones past numberOfSlots in an overflow menu, and an optional "extension" item (Sections) below.
Item {
    id: lomiriCompatHeader

    property string title
    property string subtitle
    property Item contents: null
    property Item extension: null
    readonly property ActionBar leadingActionBar: ActionBar { numberOfSlots: 1 }
    readonly property ActionBar trailingActionBar: ActionBar {}

    readonly property var lomiriCompatPage: parent && parent.pageStack !== undefined ? parent : null
    readonly property bool lomiriCompatCanGoBack: lomiriCompatPage !== null && lomiriCompatPage.pageStack !== null &&
                                                  lomiriCompatPage.pageStack.depth > 1 &&
                                                  lomiriCompatPage.pageStack.currentPage === lomiriCompatPage
    readonly property var lomiriCompatLeading: {
        const actions = Array.from(leadingActionBar.actions).filter(a => a.visible !== false)
        return actions.length > 0 ? actions : (lomiriCompatCanGoBack ? [lomiriCompatBack] : [])
    }
    readonly property var lomiriCompatTrailing: Array.from(trailingActionBar.actions).filter(a => a.visible !== false)
    readonly property int lomiriCompatShown: lomiriCompatTrailing.length > trailingActionBar.numberOfSlots
                                             ? Math.max(0, trailingActionBar.numberOfSlots - 1)
                                             : lomiriCompatTrailing.length

    width: parent ? parent.width : units.gu(40)
    height: units.gu(6) + (extension ? extension.height : 0)

    onContentsChanged: if (contents) contents.parent = lomiriCompatTitleArea
    onExtensionChanged: if (extension) extension.parent = lomiriCompatHeader
    Component.onCompleted: {
        if (contents)
            contents.parent = lomiriCompatTitleArea
        if (extension)
            extension.parent = lomiriCompatHeader
    }

    property QtObject lomiriCompatBack: Action {
        iconName: "back"
        text: "Back"
        onTriggered: lomiriCompatHeader.lomiriCompatPage.pageStack.pop()
    }

    component LomiriCompatActionButton: B.AbstractButton {
        property QtObject lomiriCompatAction

        width: units.gu(5.5)
        height: units.gu(6)
        enabled: lomiriCompatAction ? lomiriCompatAction.enabled : false
        focusPolicy: Qt.NoFocus
        onClicked: lomiriCompatAction.trigger()

        Rectangle {
            anchors.centerIn: parent
            width: units.gu(4.5)
            height: width
            radius: width / 2
            color: parent.pressed ? theme.palette.highlighted.background : "transparent"
        }
        Icon {
            anchors.centerIn: parent
            width: units.gu(2.5)
            height: width
            name: parent.lomiriCompatAction ? parent.lomiriCompatAction.iconName : ""
            opacity: parent.enabled ? 1 : 0.4
        }
    }

    Rectangle {
        anchors.fill: parent
        color: theme.palette.normal.background
    }

    Row {
        id: lomiriCompatLeadingRow

        x: units.gu(0.5)
        height: units.gu(6)

        Repeater {
            model: lomiriCompatHeader.lomiriCompatLeading
            LomiriCompatActionButton { lomiriCompatAction: modelData }
        }
    }

    Item {
        id: lomiriCompatTitleArea

        x: lomiriCompatLeadingRow.width > 0 ? lomiriCompatLeadingRow.x + lomiriCompatLeadingRow.width + units.gu(0.5) : units.gu(2)
        width: lomiriCompatTrailingRow.x - x - units.gu(0.5)
        height: units.gu(6)

        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            visible: lomiriCompatHeader.contents === null

            Label {
                width: parent.width
                text: lomiriCompatHeader.title
                textSize: Label.Large
                elide: Text.ElideRight
            }
            Label {
                width: parent.width
                visible: text !== ""
                text: lomiriCompatHeader.subtitle
                textSize: Label.Small
                elide: Text.ElideRight
                color: theme.palette.normal.backgroundSecondaryText
            }
        }
    }

    Row {
        id: lomiriCompatTrailingRow

        x: lomiriCompatHeader.width - width - units.gu(0.5)
        height: units.gu(6)

        Repeater {
            model: lomiriCompatHeader.lomiriCompatTrailing.slice(0, lomiriCompatHeader.lomiriCompatShown)
            LomiriCompatActionButton { lomiriCompatAction: modelData }
        }
        LomiriCompatActionButton {
            id: lomiriCompatOverflowButton
            visible: lomiriCompatHeader.lomiriCompatShown < lomiriCompatHeader.lomiriCompatTrailing.length
            lomiriCompatAction: Action {
                iconName: "contextual-menu"
                text: "More"
                onTriggered: lomiriCompatOverflow.open()
            }
        }
    }

    B.Menu {
        id: lomiriCompatOverflow

        x: lomiriCompatHeader.width - width - units.gu(0.5)
        y: units.gu(5)
        width: units.gu(28)
        palette.window: theme.palette.normal.overlay
        palette.windowText: theme.palette.normal.overlayText
        palette.light: theme.palette.highlighted.background
        palette.midlight: theme.palette.highlighted.background
        palette.dark: theme.palette.normal.base
        palette.mid: theme.palette.normal.base

        Instantiator {
            model: lomiriCompatHeader.lomiriCompatTrailing.slice(lomiriCompatHeader.lomiriCompatShown)
            delegate: B.MenuItem {
                required property var modelData
                text: modelData.text
                enabled: modelData.enabled
                height: units.gu(6)
                font.pixelSize: units.dp(15)
                onTriggered: modelData.trigger()
            }
            onObjectAdded: (index, object) => lomiriCompatOverflow.insertItem(index, object)
            onObjectRemoved: (index, object) => lomiriCompatOverflow.removeItem(object)
        }
    }

    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: units.dp(1)
        color: theme.palette.normal.base
    }
}
