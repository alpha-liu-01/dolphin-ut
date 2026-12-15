// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

pragma Singleton

import QtQuick

// Lomiri.Content's ContentHub (stand-in): there is no content-hub outside Ubuntu Touch, so nothing
// is ever shared to the app this way; the signals exist for Main.qml's Connections. Import Games
// and Send to Another App have their own pages here (qml/+linux/).
QtObject {
    signal importRequested(var transfer)
    signal shareRequested(var transfer)
    signal exportRequested(var transfer)
}
