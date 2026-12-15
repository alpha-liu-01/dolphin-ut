// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Effects

// Lomiri's LomiriShape (stand-in): a rounded rectangle in backgroundColor, or "source" (an Image,
// usually a hidden child) drawn rounded, cropped with sourceFillMode PreserveAspectCrop, with a drop
// shadow for aspect DropShadow.
Item {
    id: lomiriCompatShape

    enum Aspect { Flat, Inset, DropShadow }
    enum FillMode { Stretch, PreserveAspectFit, PreserveAspectCrop, Pad }

    property int aspect: LomiriShape.Inset
    property color backgroundColor: theme.palette.normal.base
    property color color: backgroundColor
    property var source: null
    property int sourceFillMode: LomiriShape.Stretch
    property string radius: "small"
    readonly property real lomiriCompatRadius: radius === "large" ? units.gu(2) : radius === "medium" ? units.gu(1.5) : units.gu(1)

    function lomiriCompatSetUpSource() {
        if (!source)
            return
        source.width = Qt.binding(() => lomiriCompatShape.width)
        source.height = Qt.binding(() => lomiriCompatShape.height)
        if ("fillMode" in source) {
            source.fillMode = sourceFillMode === LomiriShape.PreserveAspectCrop ? Image.PreserveAspectCrop
                            : sourceFillMode === LomiriShape.PreserveAspectFit ? Image.PreserveAspectFit
                            : sourceFillMode === LomiriShape.Pad ? Image.Pad : Image.Stretch
        }
    }
    onSourceChanged: lomiriCompatSetUpSource()
    onSourceFillModeChanged: lomiriCompatSetUpSource()
    Component.onCompleted: lomiriCompatSetUpSource()

    Rectangle {
        id: lomiriCompatBackground
        anchors.fill: parent
        z: -2
        radius: lomiriCompatShape.lomiriCompatRadius
        color: lomiriCompatShape.backgroundColor
        visible: !lomiriCompatShape.source
    }

    Rectangle {
        id: lomiriCompatMask
        anchors.fill: parent
        radius: lomiriCompatShape.lomiriCompatRadius
        visible: false
        layer.enabled: true
    }

    MultiEffect {
        anchors.fill: parent
        z: -1
        visible: !!lomiriCompatShape.source
        source: lomiriCompatShape.source
        maskEnabled: true
        maskSource: lomiriCompatMask
        shadowEnabled: lomiriCompatShape.aspect === LomiriShape.DropShadow
        shadowBlur: 0.4
        shadowOpacity: 0.35
        shadowVerticalOffset: units.dp(2)
        autoPaddingEnabled: true
    }
}
