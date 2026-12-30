// Background of the panels: translucent gray, or blurred wallpaper made darker.
// Whatever is behind it must be transparent, for the blur of Hyprland
import QtQuick

Item {
    property real dim: Style.backgroundDim
    Image {
        anchors.fill: parent
        visible: Style.followWallpaper
        source: !visible ? "" : Style.wallpaperSource // changes with each new image, so it can be shared
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(Style.followWallpaper ? Style.surface : Style.gray, parent.dim)
    }
}
