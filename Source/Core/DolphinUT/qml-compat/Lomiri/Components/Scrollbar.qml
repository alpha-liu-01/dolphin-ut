// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls.Basic as B

// Lomiri's Scrollbar (stand-in): a scroll bar along flickableItem's trailing edge (a sibling of it,
// as in Lomiri), shown while it moves; dragging it scrolls.
B.ScrollBar {
    id: lomiriCompatScrollbar

    property Item flickableItem: null
    property int align: Qt.AlignTrailing

    orientation: Qt.Vertical
    anchors {
        top: flickableItem ? flickableItem.top : undefined
        bottom: flickableItem ? flickableItem.bottom : undefined
        right: flickableItem && align !== Qt.AlignLeading ? flickableItem.right : undefined
        left: flickableItem && align === Qt.AlignLeading ? flickableItem.left : undefined
    }
    size: flickableItem ? flickableItem.visibleArea.heightRatio : 1
    position: flickableItem ? flickableItem.visibleArea.yPosition : 0
    active: flickableItem ? (flickableItem.moving || pressed) : false
    policy: B.ScrollBar.AsNeeded
    onPositionChanged: {
        if (pressed && flickableItem)
            flickableItem.contentY = position * flickableItem.contentHeight + flickableItem.originY
    }
    contentItem: Rectangle {
        implicitWidth: units.dp(6)
        radius: width / 2
        color: theme.palette.normal.backgroundSecondaryText
        opacity: lomiriCompatScrollbar.active ? 0.6 : 0
        Behavior on opacity { NumberAnimation { duration: 300 } }
    }
}
