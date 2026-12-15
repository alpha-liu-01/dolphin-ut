// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls.Basic as B
import Lomiri.Components

// Lomiri's Dialog (stand-in): a modal card with a title and text, then its children in a column
// (buttons, list items and fields across its width), scrolling when taller than the window.
// Opened and closed by PopupUtils; it destroys itself once closed.
B.Popup {
    id: lomiriCompatDialog

    property string title
    property string text
    property Item caller: null
    default property alias contents: lomiriCompatDialogColumn.data

    // PopupUtils makes the window's root item the parent: centred on the window.
    anchors.centerIn: parent
    modal: true
    dim: true
    focus: true
    closePolicy: B.Popup.CloseOnEscape
    width: Math.min(parent ? parent.width - units.gu(4) : units.gu(40), units.gu(48))
    height: Math.min(lomiriCompatFlick.contentHeight + topPadding + bottomPadding,
                     parent ? parent.height - units.gu(6) : units.gu(60))
    padding: units.gu(2)
    onClosed: destroy()

    B.Overlay.modal: Rectangle {
        color: "#80000000"
    }
    background: Rectangle {
        radius: units.gu(1.5)
        color: theme.palette.normal.overlay
    }

    function lomiriCompatFit() {
        for (let i = 0; i < lomiriCompatDialogColumn.children.length; ++i) {
            const child = lomiriCompatDialogColumn.children[i]
            if (child.lomiriCompatFillDialog === true)
                child.width = Qt.binding(() => lomiriCompatDialogColumn.width)
        }
    }

    contentItem: Flickable {
        id: lomiriCompatFlick

        clip: true
        contentWidth: width
        contentHeight: lomiriCompatDialogBody.height
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: lomiriCompatDialogBody

            width: lomiriCompatFlick.width
            spacing: units.gu(1.5)

            Label {
                width: parent.width
                visible: text !== ""
                text: lomiriCompatDialog.title
                textSize: Label.Large
                wrapMode: Text.Wrap
                horizontalAlignment: Text.AlignHCenter
                color: theme.palette.normal.overlayText
            }
            Label {
                width: parent.width
                visible: text !== ""
                text: lomiriCompatDialog.text
                wrapMode: Text.Wrap
                horizontalAlignment: Text.AlignHCenter
                color: theme.palette.normal.overlaySecondaryText
            }
            Column {
                id: lomiriCompatDialogColumn

                width: parent.width
                spacing: units.gu(1)
                onChildrenChanged: lomiriCompatDialog.lomiriCompatFit()
            }
        }
    }
}
