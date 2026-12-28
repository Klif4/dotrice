// Content of one notification, for the popups and for the list.
import QtQuick
import Quickshell
import "../shared"

Item {
    id: card
    required property var note // Notification
    property string when: ""
    property int maxLines: 4
    property bool showActions: true
    property bool showClose: true
    signal closeClicked
    signal actionClicked(var action)

    readonly property var actions: note ? note.actions.filter(a => a.identifier !== "default" && a.text) : []
    // Picture sent by the app, else its icon
    readonly property string picture: {
        if (!note)
            return "";
        // An icon name is checked first: a missing one would show as a pink square
        const named = "image://icon/";
        if (note.image && !note.image.startsWith(named))
            return note.image;
        for (const name of [note.image.slice(named.length), note.appIcon, note.desktopEntry, note.appName.toLowerCase()]) {
            if (!name)
                continue;
            if (name.startsWith("/"))
                return "file://" + name;
            if (name.startsWith("file:"))
                return name;
            const path = Quickshell.iconPath(name, true);
            if (path)
                return path;
        }
        return "";
    }

    // Always shown as plain text: tags are removed, nothing is loaded from the network
    function plain(s) {
        return s.replace(/<br\s*\/?>/gi, "\n").replace(/<\/?(b|i|u|a|img|span|big|small|tt|p)\b[^>]*>/gi, "")
            .replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, '"')
            .replace(/&(apos|#39);/g, "'").replace(/&amp;/g, "&").trim();
    }

    implicitHeight: Math.max(64, texts.implicitHeight + 24)

    Item {
        id: icon
        x: 12; y: 12
        width: 40; height: 40
        Image {
            id: image
            anchors.fill: parent
            source: card.picture
            sourceSize: Qt.size(96, 96)
            fillMode: Image.PreserveAspectFit
            asynchronous: true
        }
        Text {
            anchors.centerIn: parent
            visible: image.status !== Image.Ready && image.status !== Image.Loading
            text: String.fromCodePoint(0xF009A)
            color: Style.primary
            font.family: Style.iconFamily
            font.pixelSize: 26
        }
    }
    Column {
        id: texts
        anchors.left: icon.right
        anchors.leftMargin: 12
        anchors.right: parent.right
        anchors.rightMargin: 12
        y: 12
        spacing: 2

        Item {
            width: parent.width
            height: 18
            Label {
                width: parent.width - 28 - time.width
                text: card.note ? card.note.appName || "Notification" : ""
                elide: Text.ElideRight
                maximumLineCount: 1
                font.pixelSize: 12
                opacity: 0.7
            }
            Label {
                id: time
                anchors.right: parent.right
                anchors.rightMargin: 22
                text: card.when
                font.pixelSize: 12
                opacity: 0.7
            }
            Text {
                visible: card.showClose
                anchors.right: parent.right
                text: String.fromCodePoint(0xF0156)
                color: Style.primary
                font.family: Style.iconFamily
                font.pixelSize: 16
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -8
                    cursorShape: Qt.PointingHandCursor
                    onClicked: card.closeClicked()
                }
            }
        }
        Label {
            width: parent.width
            visible: text !== ""
            text: card.note ? card.plain(card.note.summary) : ""
            font.weight: Font.DemiBold
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }
        Label {
            width: parent.width
            visible: text !== ""
            text: card.note ? card.plain(card.note.body) : ""
            font.pixelSize: 14
            opacity: 0.85
            wrapMode: Text.Wrap
            maximumLineCount: card.maxLines
            elide: Text.ElideRight
        }
        Flow {
            width: parent.width
            visible: card.showActions && card.actions.length > 0
            topPadding: 8
            spacing: 6
            Repeater {
                model: card.actions
                Rectangle {
                    id: button
                    required property var modelData
                    width: Math.min(actionText.implicitWidth + 24, texts.width)
                    height: 30
                    color: mouse.containsMouse ? Style.selection : Style.field
                    border.color: Style.outline
                    border.width: Style.outlineWidth
                    Label {
                        id: actionText
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, parent.width - 12)
                        elide: Text.ElideRight
                        text: button.modelData.text
                        font.pixelSize: 13
                    }
                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: card.actionClicked(button.modelData)
                    }
                }
            }
        }
    }
}
