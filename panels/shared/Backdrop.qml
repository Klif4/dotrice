// Blurred wallpaper with the darkness of Style.qml
import QtQuick

Item {
    property real dim: Style.backgroundDim
    Image {
        anchors.fill: parent
        source: Style.wallpaperSource // changes with each new image, so it can be shared
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(Style.surface, parent.dim)
    }
}
