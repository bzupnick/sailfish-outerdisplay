import QtQuick 2.0
import Sailfish.Silica 1.0
import Nemo.Configuration 1.0
import "Version.js" as Ver

CoverBackground {
    ConfigurationValue { id: viewKey; key: "/desktop/lipstick-jolla-home/aux_display_view"; defaultValue: "" }

    Column {
        anchors.centerIn: parent
        width: parent.width - 2 * Theme.paddingLarge
        spacing: Theme.paddingSmall
        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: "Outer Display"
            color: Theme.highlightColor
        }
        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: Theme.fontSizeSmall
            text: viewKey.value.indexOf("/usr/share/outerdisplay/") === 0 ? qsTr("readable face") : qsTr("original face")
        }
    }
}
