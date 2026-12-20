import QtQuick 2.6

// One line of text. If it is wider than the item it holds still for a
// moment, scrolls slowly to its end, holds again, snaps back and repeats.
// Shorter text is centred and never moves.
Item {
    id: root

    property alias text: label.text
    property alias color: label.color
    property alias font: label.font
    property alias renderType: label.renderType
    property bool active: true
    property int holdMs: 2000
    property real pixelsPerSecond: 18

    readonly property bool overflow: label.implicitWidth > width

    height: label.implicitHeight
    clip: true

    Text {
        id: label
        anchors.horizontalCenter: root.overflow ? undefined : root.horizontalCenter
        onTextChanged: scroller.restart()
    }

    SequentialAnimation {
        id: scroller
        running: root.overflow && root.active
        loops: Animation.Infinite

        PropertyAction { target: label; property: "x"; value: 0 }
        PauseAnimation { duration: root.holdMs }
        NumberAnimation {
            target: label
            property: "x"
            to: root.width - label.implicitWidth
            duration: Math.max(1500, (label.implicitWidth - root.width) / root.pixelsPerSecond * 1000)
        }
        PauseAnimation { duration: root.holdMs }
    }
}
