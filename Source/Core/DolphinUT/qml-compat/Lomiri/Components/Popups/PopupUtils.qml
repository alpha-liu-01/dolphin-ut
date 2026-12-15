// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

pragma Singleton

import QtQuick

// Lomiri's PopupUtils (stand-in): open(component or URL, caller, properties) creates the popup and
// opens it; close(popup) closes it (a Dialog then destroys itself).
QtObject {
    function open(popup, caller, params) {
        const component = popup && typeof popup.createObject === "function" ? popup : Qt.createComponent(popup)
        if (component.status === Component.Error) {
            console.warn("PopupUtils.open: " + component.errorString())
            return null
        }
        // The window's root item, so a Popup centres on the window.
        let root = caller || null
        while (root && root.parent)
            root = root.parent
        const properties = Object.assign({}, params || {})
        if (caller)
            properties.caller = caller
        if (root)
            properties.parent = root
        const object = component.createObject(root, properties)
        if (!object) {
            console.warn("PopupUtils.open: " + component.errorString())
            return null
        }
        if (typeof object.open === "function")
            object.open()
        else if (typeof object.show === "function")
            object.show()
        return object
    }

    function close(popup) {
        if (!popup)
            return
        if (typeof popup.close === "function")
            popup.close()
        else if (typeof popup.hide === "function")
            popup.hide()
        else
            popup.destroy()
    }
}
