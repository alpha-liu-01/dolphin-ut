// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls.Basic as B
import Lomiri.Components

// Lomiri's DatePicker (stand-in): wheels for the fields in "mode" ("Years|Months|Days",
// "Hours|Minutes", ...); "date" follows them, kept within minimum and maximum.
Item {
    id: lomiriCompatPicker

    property var date: new Date()
    property var minimum: new Date(1900, 0, 1)
    property var maximum: new Date(2099, 11, 31, 23, 59)
    property string mode: "Years|Months|Days"
    property string locale: Qt.locale().name
    readonly property bool moving: false

    readonly property var lomiriCompatFields: mode.split("|")
    property bool lomiriCompatSyncing: false

    implicitWidth: units.gu(36)
    implicitHeight: units.gu(18)
    width: parent ? parent.width : implicitWidth
    height: implicitHeight

    function lomiriCompatDaysIn(year, month) {
        return new Date(year, month + 1, 0).getDate()
    }
    function lomiriCompatCount(field) {
        const d = date
        switch (field) {
        case "Years": return Math.max(1, maximum.getFullYear() - minimum.getFullYear() + 1)
        case "Months": return 12
        case "Days": return lomiriCompatDaysIn(d.getFullYear(), d.getMonth())
        case "Hours": return 24
        case "Minutes": return 60
        case "Seconds": return 60
        }
        return 0
    }
    function lomiriCompatIndex(field) {
        const d = date
        switch (field) {
        case "Years": return d.getFullYear() - minimum.getFullYear()
        case "Months": return d.getMonth()
        case "Days": return d.getDate() - 1
        case "Hours": return d.getHours()
        case "Minutes": return d.getMinutes()
        case "Seconds": return d.getSeconds()
        }
        return 0
    }
    function lomiriCompatText(field, index) {
        switch (field) {
        case "Years": return String(minimum.getFullYear() + index)
        case "Months": return Qt.locale().monthName(index, Locale.ShortFormat)
        case "Days": return String(index + 1)
        default: return String(index).padStart(2, "0")
        }
    }
    function lomiriCompatSet(field, index) {
        if (lomiriCompatSyncing)
            return
        const d = new Date(date.getTime())
        switch (field) {
        case "Years":
        case "Months": {
            const year = field === "Years" ? minimum.getFullYear() + index : d.getFullYear()
            const month = field === "Months" ? index : d.getMonth()
            const day = Math.min(d.getDate(), lomiriCompatDaysIn(year, month))
            d.setFullYear(year, month, day)
            break
        }
        case "Days": d.setDate(index + 1); break
        case "Hours": d.setHours(index); break
        case "Minutes": d.setMinutes(index); break
        case "Seconds": d.setSeconds(index); break
        }
        if (minimum && d < minimum && lomiriCompatFields.indexOf("Years") >= 0)
            d.setTime(minimum.getTime())
        if (maximum && d > maximum && lomiriCompatFields.indexOf("Years") >= 0)
            d.setTime(maximum.getTime())
        date = d
    }

    Row {
        anchors.fill: parent

        Repeater {
            id: lomiriCompatWheels
            model: lomiriCompatPicker.lomiriCompatFields

            B.Tumbler {
                id: lomiriCompatWheel

                readonly property string field: modelData

                width: lomiriCompatPicker.width / lomiriCompatWheels.count
                height: lomiriCompatPicker.height
                visibleItemCount: 5
                wrap: field !== "Years"
                model: lomiriCompatPicker.lomiriCompatCount(field)
                currentIndex: lomiriCompatPicker.lomiriCompatIndex(field)
                onCurrentIndexChanged: lomiriCompatPicker.lomiriCompatSet(field, currentIndex)

                delegate: Label {
                    required property int index
                    text: lomiriCompatPicker.lomiriCompatText(lomiriCompatWheel.field, index)
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    textSize: Label.Large
                    opacity: 1.0 - Math.abs(B.Tumbler.displacement) / (lomiriCompatWheel.visibleItemCount / 2)
                    color: Math.abs(B.Tumbler.displacement) < 0.5 ? theme.palette.normal.backgroundText
                                                                   : theme.palette.normal.backgroundSecondaryText
                }

                // The date changed elsewhere (another wheel, a clamp): follow it without a loop.
                Connections {
                    target: lomiriCompatPicker
                    function onDateChanged() {
                        const wanted = lomiriCompatPicker.lomiriCompatIndex(lomiriCompatWheel.field)
                        if (lomiriCompatWheel.currentIndex !== wanted && !lomiriCompatWheel.moving) {
                            lomiriCompatPicker.lomiriCompatSyncing = true
                            lomiriCompatWheel.currentIndex = wanted
                            lomiriCompatPicker.lomiriCompatSyncing = false
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        anchors.centerIn: parent
        width: parent.width
        height: parent.height / 5
        color: "transparent"
        border.color: theme.palette.normal.base
        border.width: units.dp(1)
        radius: units.dp(6)
    }
}
