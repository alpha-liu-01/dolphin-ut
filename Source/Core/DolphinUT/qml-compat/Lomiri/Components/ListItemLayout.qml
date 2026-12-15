// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick

// Lomiri's ListItemLayout (stand-in): title, subtitle and summary in the middle; the items inside
// it are slots, put at the start (SlotsLayout.Leading or First) or the end (Trailing, the default,
// or Last), all centred vertically. padding.leading/trailing/top/bottom as Lomiri's.
Item {
    id: lomiriCompatLayout

    default property list<Item> lomiriCompatSlots
    readonly property alias title: lomiriCompatTitle
    readonly property alias subtitle: lomiriCompatSubtitle
    readonly property alias summary: lomiriCompatSummary
    readonly property alias mainSlot: lomiriCompatMain
    // A named type, so that "padding.leading: 0" resolves.
    component LomiriCompatPadding: QtObject {
        property real leading: units.gu(2)
        property real trailing: units.gu(2)
        property real top: units.gu(1.25)
        property real bottom: units.gu(1.25)
    }
    readonly property LomiriCompatPadding padding: LomiriCompatPadding {}

    width: parent ? parent.width : units.gu(40)
    height: implicitHeight
    implicitHeight: padding.top + padding.bottom
                    + Math.max(lomiriCompatMain.height, lomiriCompatLeadingRow.height,
                               lomiriCompatTrailingRow.height, units.gu(3))

    function lomiriCompatPlaceSlots() {
        for (let i = 0; i < lomiriCompatSlots.length; ++i) {
            const item = lomiriCompatSlots[i]
            const position = units.compatSlotPosition(item)
            // SlotsLayout.Leading (0) and First (1) go before the text.
            item.parent = position <= 1 ? lomiriCompatLeadingRow : lomiriCompatTrailingRow
        }
    }
    Component.onCompleted: lomiriCompatPlaceSlots()
    onLomiriCompatSlotsChanged: lomiriCompatPlaceSlots()

    data: [
        Row {
            id: lomiriCompatLeadingRow

            x: lomiriCompatLayout.padding.leading
            anchors.verticalCenter: parent.verticalCenter
            spacing: units.gu(1)
        },

        Column {
            id: lomiriCompatMain

            x: lomiriCompatLeadingRow.width > 0
               ? lomiriCompatLeadingRow.x + lomiriCompatLeadingRow.width + units.gu(1.5)
               : lomiriCompatLayout.padding.leading
            width: Math.max(0, (lomiriCompatTrailingRow.width > 0
                                ? lomiriCompatTrailingRow.x - units.gu(1.5)
                                : lomiriCompatLayout.width - lomiriCompatLayout.padding.trailing) - x)
            anchors.verticalCenter: parent.verticalCenter
            spacing: units.dp(2)

            Label {
                id: lomiriCompatTitle
                width: parent.width
                elide: Text.ElideRight
                maximumLineCount: 1
            }
            Label {
                id: lomiriCompatSubtitle
                width: parent.width
                visible: text !== ""
                textSize: Label.Small
                elide: Text.ElideRight
                maximumLineCount: 1
                color: theme.palette.normal.backgroundSecondaryText
            }
            Label {
                id: lomiriCompatSummary
                width: parent.width
                visible: text !== ""
                textSize: Label.Small
                wrapMode: Text.WordWrap
                elide: Text.ElideRight
                maximumLineCount: 2
                color: theme.palette.normal.backgroundSecondaryText
            }
        },

        Row {
            id: lomiriCompatTrailingRow

            x: lomiriCompatLayout.width - lomiriCompatLayout.padding.trailing - width
            anchors.verticalCenter: parent.verticalCenter
            spacing: units.gu(1)
        }
    ]
}
