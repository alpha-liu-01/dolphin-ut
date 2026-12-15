// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick

// Lomiri's LomiriShape (stand-in): a rounded rectangle in backgroundColor, or "source" (an Image,
// usually a hidden child) shown in its place, cropped for sourceFillMode PreserveAspectCrop, with a
// plain offset shadow for aspect DropShadow. No shader effects: the first version drew every cover
// through a MultiEffect (a rounded mask and a blurred shadow), whose buffers are made again at each
// size, and covers were corrupted after the screen rotated and back (docs/linux-mobile/
// stage4-game-window.md). A source is shown with square corners.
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
        source.parent = lomiriCompatClip
        source.x = 0
        source.y = 0
        source.width = Qt.binding(() => lomiriCompatClip.width)
        source.height = Qt.binding(() => lomiriCompatClip.height)
        if ("fillMode" in source) {
            source.fillMode = sourceFillMode === LomiriShape.PreserveAspectCrop ? Image.PreserveAspectCrop
                            : sourceFillMode === LomiriShape.PreserveAspectFit ? Image.PreserveAspectFit
                            : sourceFillMode === LomiriShape.Pad ? Image.Pad : Image.Stretch
        }
        source.visible = true
    }
    onSourceChanged: lomiriCompatSetUpSource()
    onSourceFillModeChanged: lomiriCompatSetUpSource()
    Component.onCompleted: lomiriCompatSetUpSource()

    Rectangle {
        x: units.dp(1)
        y: units.dp(2)
        width: parent.width
        height: parent.height
        z: -3
        radius: lomiriCompatShape.source ? 0 : lomiriCompatShape.lomiriCompatRadius
        color: "#40000000"
        visible: lomiriCompatShape.aspect === LomiriShape.DropShadow
    }

    Rectangle {
        anchors.fill: parent
        z: -2
        radius: lomiriCompatShape.lomiriCompatRadius
        color: lomiriCompatShape.backgroundColor
        visible: !lomiriCompatShape.source
    }

    Item {
        id: lomiriCompatClip
        anchors.fill: parent
        z: -1
        clip: true
    }
}
