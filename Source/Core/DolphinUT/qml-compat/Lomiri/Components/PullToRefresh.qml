// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls.Basic as B

// Lomiri's PullToRefresh (stand-in), declared inside a Flickable (a GridView or ListView): pulling
// the content down past the top and letting go emits refresh(); a spinner shows while refreshing.
Item {
    id: lomiriCompatPull

    // Declared inside the Flickable, this item's parent is the Flickable's contentItem.
    // (While it is being created, its parent is still the Flickable itself.)
    property Flickable target: parent instanceof Flickable ? parent
                             : parent && parent.parent instanceof Flickable ? parent.parent : null
    property bool refreshing: false
    readonly property real lomiriCompatThreshold: units.gu(8)
    readonly property real lomiriCompatPulled: target
        ? Math.max(0, (target.originY - target.topMargin) - target.contentY) : 0

    signal refresh()

    width: target ? target.width : 0
    height: units.gu(6)
    y: (target ? target.originY : 0) - height

    B.BusyIndicator {
        anchors.centerIn: parent
        width: units.gu(4)
        height: width
        running: lomiriCompatPull.refreshing
        visible: lomiriCompatPull.refreshing || lomiriCompatPull.lomiriCompatPulled > units.gu(1)
        opacity: lomiriCompatPull.refreshing ? 1 : Math.min(1, lomiriCompatPull.lomiriCompatPulled / lomiriCompatPull.lomiriCompatThreshold)
        palette.dark: theme.palette.normal.activity
    }

    Connections {
        target: lomiriCompatPull.target
        function onDragEnded() {
            if (lomiriCompatPull.lomiriCompatPulled > lomiriCompatPull.lomiriCompatThreshold && !lomiriCompatPull.refreshing)
                lomiriCompatPull.refresh()
        }
    }
}
