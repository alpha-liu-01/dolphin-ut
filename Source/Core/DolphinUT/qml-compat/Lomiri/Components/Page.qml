// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick

// Lomiri's Page (stand-in): its header (often one of its own children, and switchable) is put at the
// top; the content anchors to page.header.bottom, as in Lomiri.
Item {
    id: lomiriCompatPage

    property Item header: null
    property var pageStack: null
    property string title

    function lomiriCompatAttachHeader() {
        if (!header)
            return
        header.parent = lomiriCompatPage
        header.z = 2
        header.anchors.top = lomiriCompatPage.top
        header.anchors.left = lomiriCompatPage.left
        header.anchors.right = lomiriCompatPage.right
    }
    onHeaderChanged: lomiriCompatAttachHeader()
    Component.onCompleted: lomiriCompatAttachHeader()

    // Pages are not transparent: one under another stays hidden, but a page shown over the paused
    // game (stage 6.1) needs its own background.
    Rectangle {
        anchors.fill: parent
        z: -1
        color: theme.palette.normal.background
    }
}
