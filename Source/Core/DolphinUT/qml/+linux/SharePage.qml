// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtCore
import QtQuick
import Lomiri.Components

// Send to Another App on Linux phones (docs/linux-mobile/stage2-toolkit.md; Ubuntu Touch's is
// ../SharePage.qml, through content-hub): there is no content-hub, and other apps can open files
// anywhere in the home folder, so the file (a user data backup, a save state, a memory card) is
// saved as a copy into a folder the user picks.
Page {
    id: page

    property string path
    property string savedTo

    header: PageHeader {
        title: "Save a Copy"
        subtitle: page.path.substring(page.path.lastIndexOf("/") + 1)
    }

    function chooseFolder() {
        const picker = pageStack.push(Qt.resolvedUrl("FolderPickerPage.qml"), {
            title: "Save a Copy In",
            hint: "Open the folder to save the copy in, then tap ✓.",
            startFolder: decodeURIComponent(StandardPaths.writableLocation(StandardPaths.DocumentsLocation)
                                            .toString().replace("file://", ""))
        })
        picker.picked.connect(function (folder) {
            const copy = userData.copyOut(page.path, folder)
            page.savedTo = copy
            if (copy === "")
                emulator.appendLog("share: copying " + page.path + " to " + folder + " failed")
        })
    }

    Column {
        anchors {
            top: page.header.bottom
            topMargin: units.gu(2)
            left: parent.left
            right: parent.right
            margins: units.gu(2)
        }
        spacing: units.gu(2)

        Label {
            width: parent.width
            wrapMode: Text.Wrap
            text: page.savedTo !== "" ? "Saved as " + page.savedTo + "." :
                  "Choose a folder for a copy of " + page.path.substring(page.path.lastIndexOf("/") + 1) +
                  ". Other apps, and a computer over USB, can open it there."
        }
        Button {
            width: parent.width
            text: page.savedTo !== "" ? "Save Another Copy" : "Choose a Folder"
            color: theme.palette.normal.positive
            onClicked: page.chooseFolder()
        }
        Button {
            width: parent.width
            text: "Done"
            onClicked: pageStack.pop()
        }
    }
}
