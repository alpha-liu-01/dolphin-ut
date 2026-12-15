// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick

// Lomiri's Label (stand-in): text in the theme's colour, sized by textSize (Lomiri's modular scale
// on a 14 dp base).
Text {
    enum TextSize { XxSmall, XSmall, Small, Medium, Large, XLarge }

    property int textSize: Label.Medium

    color: theme.palette.normal.backgroundText
    linkColor: theme.palette.normal.activity
    font.pixelSize: units.dp(14) * [0.606, 0.677, 0.875, 1.0, 1.414, 1.889][textSize]
}
