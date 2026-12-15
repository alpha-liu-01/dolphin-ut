// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Window

// Lomiri's Icon (stand-in): a symbolic icon of the system's icon theme by name (Suru names are
// mapped to freedesktop ones in LomiriCompat.cpp), in one colour.
Image {
    property string name
    property color color: theme.palette.normal.backgroundText
    property color keyColor: "transparent"

    width: units.gu(2.5)
    height: width
    fillMode: Image.PreserveAspectFit
    source: theme.iconSource(name, color)
    sourceSize.width: Math.ceil(width * Screen.devicePixelRatio)
    sourceSize.height: Math.ceil(height * Screen.devicePixelRatio)
    asynchronous: false
    cache: true
}
