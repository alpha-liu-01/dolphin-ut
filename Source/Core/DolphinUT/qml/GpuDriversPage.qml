// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Lomiri.Components

// Settings → Graphics → GPU Driver (stage 4, GpuDrivers.h), as in the Android app: the phone's own
// Vulkan driver, the built-in Mesa Turnip (stage 7, on Adreno phones), or an installed driver package
// such as an Android build of Turnip. The choice applies from the next start, as the driver is
// loaded with the app.
Page {
    id: page

    header: PageHeader {
        title: "GPU Driver"
    }

    property string message: ""

    function driverName(id) {
        if (id === "")
            return "System driver"
        if (id === "@turnip")
            return "Mesa Turnip (built in)"
        const drivers = gpuDrivers.drivers
        for (let i = 0; i < drivers.length; ++i) {
            if (drivers[i].id === id)
                return drivers[i].name
        }
        return id
    }

    readonly property bool driverRestartNeeded: gpuDrivers.selected !== gpuDrivers.active
                                                && !gpuDrivers.active.startsWith("/")
    // The low GPU priority (built-in Turnip only) is also set when the app starts.
    readonly property bool priorityRestartNeeded: gpuDrivers.selected === "@turnip"
                                                  && gpuDrivers.active === "@turnip"
                                                  && gpuDrivers.lowPriority !== gpuDrivers.lowPriorityActive
    readonly property bool restartNeeded: driverRestartNeeded || priorityRestartNeeded

    function install() {
        let start = ""
        const places = storage.places()
        for (let i = 0; i < places.length; ++i) {
            if (places[i].name === "Downloads")
                start = places[i].path
        }
        const picker = pageStack.push(Qt.resolvedUrl("FolderPickerPage.qml"), {
            title: "Install Driver",
            pickFiles: true,
            extensions: ["zip"],
            startFolder: start,
            hint: "Open the folder with the driver package (.zip), then tap it."
        })
        picker.picked.connect(function (path) {
            const result = gpuDrivers.install(path)
            if (result.ok) {
                gpuDrivers.select(result.id)
                page.message = result.name + " is installed and chosen."
            } else {
                page.message = "Not installed: " + result.error
            }
        })
    }

    Flickable {
        anchors {
            top: page.header.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        contentHeight: column.height + units.gu(2)
        clip: true

        Column {
            id: column

            width: parent.width

            ListItem {
                height: statusLayout.height + (divider.visible ? divider.height : 0)
                ListItemLayout {
                    id: statusLayout
                    title.text: "In use now: " + page.driverName(gpuDrivers.active)
                    summary.text: gpuDrivers.activeError !== "" ?
                                      "The chosen driver could not be used: " + gpuDrivers.activeError :
                                  page.driverRestartNeeded ?
                                      (lomiri.canRestart ? "Restart Dolphin to use " :
                                                           "Close Dolphin (swipe it away in the app switcher) and open it again to use ") +
                                      page.driverName(gpuDrivers.selected) + "." :
                                  page.priorityRestartNeeded ?
                                      (lomiri.canRestart ? "Restart Dolphin" :
                                                           "Close Dolphin (swipe it away in the app switcher) and open it again") +
                                      " to change the GPU priority." :
                                  gpuDrivers.lowPriorityActive ?
                                      "Used by the Vulkan video backend, at a low GPU priority." :
                                      "Used by the Vulkan video backend."
                    summary.wrapMode: Text.Wrap
                    summary.maximumLineCount: 4
                    summary.color: gpuDrivers.activeError !== "" ? theme.palette.normal.negative :
                                                                   theme.palette.normal.backgroundSecondaryText
                }
            }

            // Stage 6.8: restart in place (LomiriIntegration::restart), not during a game.
            Button {
                x: units.gu(2)
                width: parent.width - units.gu(4)
                visible: page.restartNeeded && lomiri.canRestart
                enabled: emulator.state === "idle"
                text: "Restart Dolphin"
                color: theme.palette.normal.positive
                onClicked: lomiri.restart(true)
            }

            ListItem {
                height: systemLayout.height + (divider.visible ? divider.height : 0)
                onClicked: gpuDrivers.select("")
                ListItemLayout {
                    id: systemLayout
                    title.text: "System driver"
                    // Linux phones (stage 5): the driver the system's Vulkan loader finds, by its name.
                    summary.text: platform.name !== "linux" ? "The phone's own Qualcomm driver." :
                                  gpuDrivers.systemDriver === "?" ? "The system's Vulkan driver." :
                                  gpuDrivers.systemDriver === "" ? "This system has no Vulkan driver: Vulkan needs another one." :
                                  "The system's Vulkan driver: " + gpuDrivers.systemDriver + "."
                    summary.wrapMode: Text.Wrap
                    summary.maximumLineCount: 3
                    Icon {
                        SlotsLayout.position: SlotsLayout.Trailing
                        width: units.gu(2.5)
                        height: width
                        name: "tick"
                        visible: gpuDrivers.selected === ""
                    }
                }
            }

            Repeater {
                model: gpuDrivers.drivers
                delegate: ListItem {
                    height: driverLayout.height + (divider.visible ? divider.height : 0)
                    onClicked: gpuDrivers.select(modelData.id)
                    // The built-in Turnip comes with the app: nothing to remove.
                    leadingActions: modelData.builtin ? null : removeActions
                    ListItemActions {
                        id: removeActions
                        actions: [
                            Action {
                                iconName: "delete"
                                text: "Remove"
                                onTriggered: gpuDrivers.remove(modelData.id)
                            }
                        ]
                    }
                    ListItemLayout {
                        id: driverLayout
                        title.text: modelData.name
                        subtitle.text: [modelData.driverVersion, modelData.vendor, modelData.author,
                                        modelData.version ? "package v" + modelData.version : ""]
                                           .filter(function (part) { return part }).join(" · ")
                        summary.text: modelData.description || ""
                        summary.wrapMode: Text.Wrap
                        summary.maximumLineCount: 3
                        Icon {
                            SlotsLayout.position: SlotsLayout.Trailing
                            width: units.gu(2.5)
                            height: width
                            name: "tick"
                            visible: gpuDrivers.selected === modelData.id
                        }
                    }
                }
            }

            // Stage 7: the built-in Turnip's low GPU priority (GpuDrivers.h), off by default.
            ListItem {
                visible: gpuDrivers.selected === "@turnip"
                height: visible ? priorityLayout.height + (divider.visible ? divider.height : 0) : 0
                ListItemLayout {
                    id: priorityLayout
                    title.text: "Low GPU Priority"
                    summary.text: "Lets the phone's own drawing (the top bar, the app switcher, " +
                                  "notifications) go before the game's, so they stay smooth while a " +
                                  "game keeps the GPU busy. Demanding games can run a few percent slower. " +
                                  "Mesa Turnip (built in) only; applies from the next start."
                    summary.wrapMode: Text.Wrap
                    summary.maximumLineCount: 5
                    Switch {
                        SlotsLayout.position: SlotsLayout.Trailing
                        checked: gpuDrivers.lowPriority
                        onClicked: gpuDrivers.setLowPriority(checked)
                    }
                }
            }

            Item {
                width: parent.width
                // Driver packages: Ubuntu Touch only (stage 5 of docs/linux-mobile/roadmap.md).
                visible: gpuDrivers.packagesSupported
                height: visible ? units.gu(8) : 0
                Button {
                    anchors.centerIn: parent
                    text: "Install Driver…"
                    onClicked: page.install()
                }
            }

            Label {
                width: parent.width
                padding: units.gu(2)
                topPadding: 0
                visible: page.message !== ""
                text: page.message
                wrapMode: Text.Wrap
            }

            Label {
                width: parent.width
                padding: units.gu(2)
                topPadding: 0
                wrapMode: Text.Wrap
                color: theme.palette.normal.backgroundSecondaryText
                text: (gpuDrivers.drivers.length > 0 && gpuDrivers.drivers[0].builtin ?
                           "Mesa Turnip (built in) comes with Dolphin: Mesa's open-source driver for " +
                           "Adreno GPUs, built for " + (platform.name === "linux" ? "Linux phones" : "Ubuntu Touch") + ". " : "") +
                      (gpuDrivers.packagesSupported ?
                           "Driver packages are zip files with a meta.json, the format of the Android app " +
                           "(for example Mesa Turnip builds for Adreno). Other drivers are not tested by " +
                           "Dolphin: if games fail with one, choose the system driver. Swipe an installed " +
                           "driver to the right to remove it." :
                           "The OpenGL ES video backend always uses the system's own driver; this choice is for Vulkan.")
            }
        }
    }
}
