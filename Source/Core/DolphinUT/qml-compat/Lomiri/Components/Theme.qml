// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick

// The "theme" context property (LomiriCompat.cpp): Lomiri's palette names, with Adwaita's colours so
// the app looks at home in Phosh, light or dark as the system's style (Qt.styleHints.colorScheme).
// Only the entries the pages read are filled in.
QtObject {
    id: lomiriCompatTheme

    readonly property bool dark: Qt.styleHints.colorScheme === Qt.ColorScheme.Dark
    readonly property string name: dark ? "Lomiri.Components.Themes.SuruDark" : "Lomiri.Components.Themes.Ambiance"

    readonly property QtObject palette: QtObject {
        readonly property QtObject normal: QtObject {
            readonly property color background: lomiriCompatTheme.dark ? "#242424" : "#fafafa"
            readonly property color backgroundText: lomiriCompatTheme.dark ? "#ffffff" : "#1e1e1e"
            readonly property color backgroundSecondaryText: lomiriCompatTheme.dark ? "#a0a0a0" : "#6e6e6e"
            readonly property color backgroundTertiaryText: lomiriCompatTheme.dark ? "#808080" : "#9a9a9a"
            readonly property color base: lomiriCompatTheme.dark ? "#3a3a3a" : "#e6e6e6"
            readonly property color baseText: lomiriCompatTheme.dark ? "#c0c0c0" : "#5e5e5e"
            readonly property color foreground: lomiriCompatTheme.dark ? "#303030" : "#ffffff"
            readonly property color foregroundText: lomiriCompatTheme.dark ? "#ffffff" : "#1e1e1e"
            readonly property color overlay: lomiriCompatTheme.dark ? "#383838" : "#ffffff"
            readonly property color overlayText: lomiriCompatTheme.dark ? "#ffffff" : "#1e1e1e"
            readonly property color overlaySecondaryText: lomiriCompatTheme.dark ? "#a0a0a0" : "#6e6e6e"
            readonly property color field: lomiriCompatTheme.dark ? "#2e2e2e" : "#ffffff"
            readonly property color fieldText: lomiriCompatTheme.dark ? "#ffffff" : "#1e1e1e"
            readonly property color positive: "#2ec27e"
            readonly property color positiveText: "#ffffff"
            readonly property color negative: "#e01b24"
            readonly property color negativeText: "#ffffff"
            readonly property color activity: "#3584e4"
            readonly property color activityText: "#ffffff"
            readonly property color selection: lomiriCompatTheme.dark ? "#2a4a72" : "#cce0f8"
            readonly property color raised: lomiriCompatTheme.dark ? "#4a4a4a" : "#d6d6d6"
            readonly property color raisedText: lomiriCompatTheme.dark ? "#ffffff" : "#1e1e1e"
        }
        readonly property QtObject highlighted: QtObject {
            readonly property color background: lomiriCompatTheme.dark ? "#3a3a3a" : "#e0e0e0"
            readonly property color backgroundText: lomiriCompatTheme.dark ? "#ffffff" : "#1e1e1e"
            readonly property color base: lomiriCompatTheme.dark ? "#4a4a4a" : "#d6d6d6"
            readonly property color foreground: lomiriCompatTheme.dark ? "#3a3a3a" : "#ededed"
        }
        readonly property QtObject disabled: QtObject {
            readonly property color backgroundText: lomiriCompatTheme.dark ? "#707070" : "#a8a8a8"
            readonly property color base: lomiriCompatTheme.dark ? "#303030" : "#ededed"
        }
    }

    // A readable text colour on top of BACKGROUND.
    function contrastText(background) {
        const c = Qt.color(background)
        return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b > 0.6 ? "#1e1e1e" : "#ffffff"
    }

    // image://lomiri-icon/ URL for a symbolic icon in COLOR (LomiriCompat.cpp).
    function iconSource(name, color) {
        if (!name)
            return ""
        const c = Qt.color(color)
        const hex = "%1%2%3%4".arg(Math.round(c.r * 255).toString(16).padStart(2, "0"))
                              .arg(Math.round(c.g * 255).toString(16).padStart(2, "0"))
                              .arg(Math.round(c.b * 255).toString(16).padStart(2, "0"))
                              .arg(Math.round(c.a * 255).toString(16).padStart(2, "0"))
        // AARRGGBB without "#" (a "#" would start the URL's fragment); QColor's order.
        return "image://lomiri-icon/" + name + "/" + hex.substring(6) + hex.substring(0, 6)
    }
}
