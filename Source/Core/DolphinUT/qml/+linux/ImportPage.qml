// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtCore
import QtQuick
import QtQuick.Dialogs
import Lomiri.Components

// Import Games on Linux phones (docs/linux-mobile/stage2-toolkit.md; Ubuntu Touch's is
// ../ImportPage.qml, through content-hub). The system's file chooser (the desktop portal's when Qt
// has one, else Qt's own) picks the games; they are linked or copied into the games folder and the
// picked files stay where they were (storage.importFiles with keepOriginals). Main.qml shows the
// result.
Page {
    id: page

    property bool importing: false

    header: PageHeader {
        title: "Import Games"
    }

    FileDialog {
        id: fileDialog

        title: "Import Games"
        fileMode: FileDialog.OpenFiles
        currentFolder: StandardPaths.writableLocation(StandardPaths.DownloadLocation)
        nameFilters: ["GameCube and Wii games (*.iso *.gcm *.tgc *.ciso *.gcz *.wbfs *.wia *.rvz *.nfs *.wad *.dol *.elf *.json)",
                      "GPU driver packages (*.zip)", "All files (*)"]
        onAccepted: {
            emulator.appendLog("import: " + selectedFiles.length + " files picked")
            page.importing = storage.importFiles(selectedFiles, true)
            if (!page.importing)
                pageStack.pop()
        }
        onRejected: pageStack.pop()
    }

    Component.onCompleted: Qt.callLater(fileDialog.open)

    Column {
        anchors.centerIn: parent
        width: parent.width - units.gu(4)
        spacing: units.gu(2)

        ActivityIndicator {
            anchors.horizontalCenter: parent.horizontalCenter
            running: true
        }
        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: page.importing ? "Copying the games into " + storage.gamesFolder + "…" :
                                   "Choose the games to import…"
        }
    }

    Connections {
        target: storage
        function onImportFinished(result) {
            if (!page.importing)
                return
            page.importing = false
            pageStack.pop()
        }
    }
}
