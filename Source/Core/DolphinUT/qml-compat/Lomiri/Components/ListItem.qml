// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick

// Lomiri's ListItem (stand-in): a full-width row with a divider. clicked and pressAndHold come from
// the parts of the row that do not take the touch themselves (a Switch inside keeps its own). With
// leadingActions, a swipe to the right uncovers their buttons, as Lomiri's.
Item {
    id: lomiriCompatListItem

    default property alias lomiriCompatContents: lomiriCompatContent.data
    readonly property alias contentItem: lomiriCompatContent
    readonly property alias divider: lomiriCompatDivider
    property color color: "transparent"
    property color highlightColor: theme.palette.highlighted.background
    property QtObject leadingActions: null
    property QtObject trailingActions: null
    property QtObject action: null
    property bool selected: false
    property bool selectMode: false
    readonly property bool pressed: lomiriCompatTouch.pressed && !lomiriCompatTouch.drag.active
    readonly property bool lomiriCompatFillDialog: true

    signal clicked()
    signal pressAndHold()

    readonly property var lomiriCompatLeading: leadingActions
        ? Array.from(leadingActions.actions).filter(a => a.visible !== false) : []
    readonly property real lomiriCompatPanelWidth: lomiriCompatLeading.length * units.gu(7)

    width: parent ? parent.width : units.gu(40)
    implicitHeight: units.gu(7)
    clip: lomiriCompatPanelWidth > 0

    function lomiriCompatClose() {
        lomiriCompatContent.x = 0
    }

    data: [
        // The swipe actions, under the row.
        Rectangle {
            visible: lomiriCompatContent.x > 0
            width: lomiriCompatListItem.lomiriCompatPanelWidth
            height: lomiriCompatContent.height
            color: theme.palette.normal.negative

            Row {
                anchors.fill: parent

                Repeater {
                    model: lomiriCompatListItem.lomiriCompatLeading

                    Item {
                        width: units.gu(7)
                        height: parent.height

                        Icon {
                            anchors.centerIn: parent
                            width: units.gu(3)
                            height: width
                            name: modelData.iconName
                            color: theme.palette.normal.negativeText
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                lomiriCompatListItem.lomiriCompatClose()
                                modelData.trigger(lomiriCompatListItem)
                            }
                        }
                    }
                }
            }
        },

        Rectangle {
            x: lomiriCompatContent.x
            width: lomiriCompatContent.width
            height: lomiriCompatContent.height
            color: lomiriCompatListItem.pressed || lomiriCompatListItem.selected
                   ? lomiriCompatListItem.highlightColor
                   : (lomiriCompatListItem.color.a > 0 ? lomiriCompatListItem.color : theme.palette.normal.background)
        },

        // Below the content, so controls in the row take their own touches first.
        MouseArea {
            id: lomiriCompatTouch

            anchors.fill: lomiriCompatContent
            enabled: lomiriCompatListItem.enabled
            drag.target: lomiriCompatListItem.lomiriCompatPanelWidth > 0 ? lomiriCompatContent : null
            drag.axis: Drag.XAxis
            drag.minimumX: 0
            drag.maximumX: lomiriCompatListItem.lomiriCompatPanelWidth
            drag.filterChildren: true
            onReleased: {
                if (!drag.target)
                    return
                lomiriCompatContent.x = lomiriCompatContent.x > lomiriCompatListItem.lomiriCompatPanelWidth / 2
                                        ? lomiriCompatListItem.lomiriCompatPanelWidth : 0
            }
            onClicked: {
                if (lomiriCompatContent.x > 0) {
                    lomiriCompatListItem.lomiriCompatClose()
                    return
                }
                if (lomiriCompatListItem.action)
                    lomiriCompatListItem.action.trigger()
                lomiriCompatListItem.clicked()
            }
            onPressAndHold: {
                if (lomiriCompatContent.x === 0)
                    lomiriCompatListItem.pressAndHold()
            }
        },

        Item {
            id: lomiriCompatContent

            width: lomiriCompatListItem.width
            height: lomiriCompatListItem.height - (lomiriCompatDivider.visible ? lomiriCompatDivider.height : 0)
            Behavior on x {
                enabled: !lomiriCompatTouch.drag.active
                NumberAnimation { duration: 150; easing.type: Easing.OutQuad }
            }
        },

        Rectangle {
            id: lomiriCompatDivider

            anchors.bottom: parent.bottom
            width: parent.width
            height: units.dp(1)
            color: theme.palette.normal.base
        }
    ]
}
