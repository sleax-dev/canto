import QtQuick

// Round photo, or the initials as Apple shows them
Rectangle {
    id: face
    property string source: ""
    property string name: ""
    readonly property string initials: name.trim() ? name.trim().split(/\s+/).map(function(w) { return w[0] }).filter(function(c, i, a) { return i === 0 || i === a.length - 1 }).join("").toLocaleUpperCase(Qt.locale()) : ""
    height: width
    radius: width / 2
    gradient: Gradient { GradientStop { position: 0; color: "#A5ABB9" } GradientStop { position: 1; color: "#7C8292" } }
    Text { anchors.centerIn: parent; visible: face.initials.length > 0; text: face.initials; font.family: Theme.fontFamily; font.pixelSize: face.width * 0.42; font.weight: Font.DemiBold; color: "#FFFFFF" }
    SfIcon { anchors.centerIn: parent; visible: !face.initials.length; width: face.width * 0.6; height: width; name: "person"; color: "#FFFFFF" }
    RoundedImage { anchors.fill: parent; radius: face.radius; source: face.source }
}
