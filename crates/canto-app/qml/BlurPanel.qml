import QtQuick
import QtQuick.Effects

// Plain frosted blur of the content behind a panel: no refraction, no specular rim.
Item {
    id: root

    property Item backdropSource: null
    property real radius: 0
    property real bottomRightRadius: radius
    property color tintColor: Theme.panelTint
    property color borderColor: "transparent"

    // mapToItem is not reactive on its own, so touch what moves the panel
    readonly property rect captureRect: {
        var moved = root.x + root.y + root.width + root.height
                  + (root.parent ? root.parent.x + root.parent.y + root.parent.width + root.parent.height : 0)
        if (!root.backdropSource) return Qt.rect(0, 0, 1, 1)
        var p = root.mapToItem(root.backdropSource, 0, 0)
        return Qt.rect(p.x, p.y, Math.max(1, root.width), Math.max(1, root.height))
    }

    // Opaque base so sharp content underneath never shows through
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        bottomRightRadius: root.bottomRightRadius
        color: Theme.bgCanvas
    }

    ShaderEffectSource {
        id: capture
        anchors.fill: parent
        visible: false
        live: root.visible && root.backdropSource !== null
        sourceItem: root.backdropSource
        sourceRect: root.captureRect
    }

    Item {
        id: mask
        anchors.fill: parent
        visible: false
        layer.enabled: true
        Rectangle { anchors.fill: parent; radius: root.radius; bottomRightRadius: root.bottomRightRadius }
    }

    MultiEffect {
        anchors.fill: parent
        visible: root.backdropSource !== null
        source: capture
        autoPaddingEnabled: false
        blurEnabled: true
        blur: 1.0
        blurMax: 48
        maskEnabled: root.radius > 0 || root.bottomRightRadius > 0
        maskSource: mask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
    }

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        bottomRightRadius: root.bottomRightRadius
        color: root.tintColor
    }
    // On its own layer: a border is not backed by the fill, so the bright blur would show through it
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        bottomRightRadius: root.bottomRightRadius
        color: "transparent"
        border.width: 1
        border.color: root.borderColor
    }
}
