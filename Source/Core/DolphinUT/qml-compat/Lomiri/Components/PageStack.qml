// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick

// Lomiri's PageStack (stand-in): push(page, properties) creates the page (a URL or a Component) and
// shows it over the others; pop() destroys the top one. Pages are created from this file, so their
// context chain runs through the document that holds the stack: they see its ids (Main.qml's
// "window", "mainView", "pageStack"), as with Lomiri.
Item {
    id: lomiriCompatPageStack

    property int depth: 0
    property Item currentPage: null
    property var lomiriCompatPages: []

    anchors.fill: parent

    function push(page, properties) {
        const component = page && typeof page.createObject === "function" ? page : Qt.createComponent(page)
        if (component.status === Component.Error) {
            console.warn("PageStack.push: " + component.errorString())
            return null
        }
        const object = component.createObject(lomiriCompatPageStack, properties || {})
        if (!object) {
            console.warn("PageStack.push: cannot create " + page + ": " + component.errorString())
            return null
        }
        object.anchors.fill = lomiriCompatPageStack
        if ("pageStack" in object)
            object.pageStack = lomiriCompatPageStack
        if (currentPage)
            currentPage.visible = false
        lomiriCompatPages.push(object)
        currentPage = object
        depth = lomiriCompatPages.length
        return object
    }

    function pop() {
        if (lomiriCompatPages.length === 0)
            return
        const top = lomiriCompatPages.pop()
        currentPage = lomiriCompatPages.length > 0 ? lomiriCompatPages[lomiriCompatPages.length - 1] : null
        if (currentPage)
            currentPage.visible = true
        depth = lomiriCompatPages.length
        top.visible = false
        top.destroy()
    }

    function clear() {
        while (lomiriCompatPages.length > 0)
            pop()
    }
}
