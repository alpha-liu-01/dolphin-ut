// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick

// Lomiri's ListItemActions (stand-in): the actions a list item shows when swiped.
QtObject {
    property list<QtObject> actions
    property Component delegate: null
}
