import QtQuick 2.0
import Sailfish.Silica 1.0
import Nemo.Configuration 1.0
import "Version.js" as Ver

Page {
    id: page

    readonly property string ourFace: Ver.facePath
    readonly property string ourPrefix: "/usr/share/outerdisplay/"
    readonly property string stockFace: "/usr/share/feature-commodore/auxdisplay/AuxDisplay.qml"
    // Any version of our face counts as "on"; toggling on always writes this version's path.
    readonly property bool enabled: viewKey.value.indexOf(ourPrefix) === 0

    ConfigurationValue { id: viewKey;        key: "/desktop/lipstick-jolla-home/aux_display_view"; defaultValue: "" }
    ConfigurationValue { id: colorKey;       key: "/desktop/lipstick-jolla-home/aux_display_color"; defaultValue: "red" }
    ConfigurationValue { id: optShowDate;    key: "/apps/outerdisplay/show_date";            defaultValue: true }
    ConfigurationValue { id: optShowNotifs;  key: "/apps/outerdisplay/show_notifications";   defaultValue: true }
    ConfigurationValue { id: optShowPercent; key: "/apps/outerdisplay/show_battery_percent"; defaultValue: true }
    ConfigurationValue { id: optPretty;      key: "/apps/outerdisplay/pretty_numbers";       defaultValue: true }
    ConfigurationValue { id: optFont;        key: "/apps/outerdisplay/font";                 defaultValue: "DejaVu Sans" }
    ConfigurationValue { id: optClockSize;   key: "/apps/outerdisplay/clock_size";           defaultValue: 46 }
    ConfigurationValue { id: optAppIcons;    key: "/apps/outerdisplay/app_icons";            defaultValue: "{}" }
    ConfigurationValue { id: optShowMedia;   key: "/apps/outerdisplay/show_media";           defaultValue: true }
    ConfigurationValue { id: optWakeSeconds; key: "/apps/outerdisplay/wake_seconds";         defaultValue: 8 }

    WakeService { id: wake }
    ConfigurationValue { id: seenApps;       key: "/apps/outerdisplay/seen_apps";            defaultValue: "{}" }
    ConfigurationValue { id: optAppNames;    key: "/apps/outerdisplay/app_names";            defaultValue: "{}" }

    function displayName(name) {
        var m = parsed(optAppNames.value)
        return m[name] || name
    }
    function setDisplayName(name, label) {
        var m = parsed(optAppNames.value)
        label = label.trim()
        if (label === "" || label === name) delete m[name]; else m[name] = label
        optAppNames.value = JSON.stringify(m)
    }

    readonly property var iconChoices: [
        "none", "icon-m-notifications", "icon-m-message", "icon-m-sms", "icon-m-chat", "icon-m-outline-chat",
        "icon-m-mail", "icon-m-missed-call", "icon-m-voicemail", "icon-m-call", "icon-m-alarm",
        "icon-m-clock", "icon-m-events", "icon-m-people", "icon-m-person", "icon-m-note",
        "icon-m-music", "icon-m-video", "icon-m-camera", "icon-m-share", "icon-m-transfer",
        "icon-m-downloads", "icon-m-cloud-download", "icon-m-bluetooth", "icon-m-location",
        "icon-m-favorite", "icon-m-warning", "icon-m-question", "icon-m-battery"
    ]
    function parsed(v) { try { return JSON.parse(v || "{}") } catch (e) { return {} } }
    readonly property var seen: parsed(seenApps.value)
    readonly property var seenNames: {
        var names = []
        for (var k in seen) names.push(k)
        names.sort()
        return names
    }
    function setAppIcon(name, icon) {
        var m = parsed(optAppIcons.value)
        if (icon === "") delete m[name]; else m[name] = icon
        optAppIcons.value = JSON.stringify(m)
    }
    function appIcon(name) {
        var m = parsed(optAppIcons.value)
        return m[name] || (seen[name] ? seen[name].icon : "icon-m-notifications")
    }

    function isOn(v) { return v !== false && v !== "false" }

    readonly property var fonts: ["DejaVu Sans", "DejaVu Sans Condensed", "Liberation Sans", "Microgramma Becker Med Extd"]
    readonly property var colors: ["red", "orange", "yellow", "green", "blue", "white", "rainbow"]

    // After an upgrade the key still names the previous version's file;
    // moving it to this version's path makes lipstick load the new face.
    Component.onCompleted: {
        var v = viewKey.value
        if (v !== page.ourFace && v.indexOf(page.ourPrefix) === 0)
            viewKey.value = page.ourFace
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height

        Column {
            id: column
            width: parent.width
            spacing: Theme.paddingMedium

            PageHeader { title: qsTr("Outer Display") }

            TextSwitch {
                text: qsTr("Use readable face")
                description: enabled
                    ? qsTr("The outer display shows this app's face")
                    : qsTr("The outer display shows the original Commodore face")
                checked: page.enabled
                automaticCheck: false
                onClicked: viewKey.value = page.enabled ? page.stockFace : page.ourFace
            }

            SectionHeader { text: qsTr("Preview") }

            // The face at double size, lit, with the current options.
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 256
                height: 320

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -Theme.paddingSmall
                    color: "black"
                    radius: Theme.paddingSmall
                    border.color: Theme.secondaryHighlightColor
                }

                Loader {
                    id: preview
                    source: "file://" + Ver.facePath
                    scale: 2
                    transformOrigin: Item.TopLeft
                    onLoaded: {
                        item.lit = true
                        item.previewCounts = [
                            { name: "Missed calls", icon: "icon-m-missed-call", count: 2 },
                            { name: "Messages", icon: "icon-m-message", count: 5 },
                            { name: "Other", icon: "icon-m-notifications", count: 1 }
                        ]
                    }
                }

                Binding {
                    target: preview.item
                    property: "previewMedia"
                    value: previewMedia.checked ? { title: "Here Without You", artist: "3 Doors Down", status: "Playing" } : null
                    when: preview.status === Loader.Ready
                }
                Binding {
                    target: preview.item
                    property: "ringing"
                    value: previewCall.checked
                    when: preview.status === Loader.Ready
                }
                Binding {
                    target: preview.item
                    property: "callerName"
                    value: "Ada Lovelace"
                    when: preview.status === Loader.Ready
                }
                Binding {
                    target: preview.item
                    property: "callerNumber"
                    value: "+15551234567"
                    when: preview.status === Loader.Ready
                }
            }

            TextSwitch {
                id: previewCall
                text: qsTr("Preview an incoming call")
            }

            TextSwitch {
                id: previewMedia
                text: qsTr("Preview music playing")
            }

            SectionHeader { text: qsTr("Options") }

            ComboBox {
                label: qsTr("Colour")
                description: qsTr("Same setting as Settings › Display › Outer display")
                currentIndex: Math.max(0, page.colors.indexOf(colorKey.value))
                menu: ContextMenu {
                    Repeater {
                        model: page.colors
                        MenuItem { text: modelData.charAt(0).toUpperCase() + modelData.slice(1) }
                    }
                }
                onCurrentIndexChanged: if (page.colors[currentIndex] !== colorKey.value) colorKey.value = page.colors[currentIndex]
            }

            ComboBox {
                label: qsTr("Font")
                currentIndex: Math.max(0, page.fonts.indexOf(optFont.value))
                menu: ContextMenu {
                    Repeater {
                        model: page.fonts
                        MenuItem { text: modelData; font.family: modelData }
                    }
                }
                onCurrentIndexChanged: if (page.fonts[currentIndex] !== optFont.value) optFont.value = page.fonts[currentIndex]
            }

            Slider {
                width: parent.width
                label: qsTr("Clock size")
                minimumValue: 32
                maximumValue: 58
                stepSize: 2
                value: parseInt(optClockSize.value) || 46
                valueText: Math.round(value)
                onReleased: optClockSize.value = Math.round(value)
            }

            TextSwitch {
                text: qsTr("Show date")
                checked: page.isOn(optShowDate.value)
                automaticCheck: false
                onClicked: optShowDate.value = !checked
            }

            TextSwitch {
                text: qsTr("Show what's playing")
                description: qsTr("Title and artist from the music player, in place of the date")
                checked: page.isOn(optShowMedia.value)
                automaticCheck: false
                onClicked: optShowMedia.value = !checked
            }

            TextSwitch {
                text: qsTr("Show notification counts")
                description: qsTr("Missed calls, messages, and other notifications")
                checked: page.isOn(optShowNotifs.value)
                automaticCheck: false
                onClicked: optShowNotifs.value = !checked
            }

            TextSwitch {
                text: qsTr("Show battery percentage")
                checked: page.isOn(optShowPercent.value)
                automaticCheck: false
                onClicked: optShowPercent.value = !checked
            }

            TextSwitch {
                text: qsTr("Format phone numbers")
                description: qsTr("+1 555 123 4567 becomes (555) 123-4567")
                checked: page.isOn(optPretty.value)
                automaticCheck: false
                onClicked: optPretty.value = !checked
            }

            SectionHeader { text: qsTr("Multifunction button") }

            TextSwitch {
                text: qsTr("Single press lights the outer display")
                description: qsTr("While the phone is closed. Double tap and long press keep their own actions.")
                checked: wake.running
                automaticCheck: false
                enabled: !wake.busy
                onClicked: wake.setOn(!wake.running)
            }

            Slider {
                width: parent.width
                label: qsTr("Stay lit for")
                minimumValue: 3
                maximumValue: 20
                stepSize: 1
                value: parseInt(optWakeSeconds.value) || 8
                valueText: Math.round(value) + " s"
                enabled: wake.running
                onReleased: optWakeSeconds.value = Math.round(value)
            }

            SectionHeader { text: qsTr("Notification icons") }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.secondaryColor
                text: page.seenNames.length > 0
                    ? qsTr("Apps that have shown a notification while the face was active. Rename them here if you like, and pick the symbol each one gets on the outer display.")
                    : qsTr("No notifications seen yet. Apps appear here after they notify while the readable face is on.")
            }

            Repeater {
                model: page.seenNames

                Column {
                    width: parent.width

                    TextField {
                        width: parent.width
                        label: modelData !== page.displayName(modelData) ? qsTr("Shown as") + " · " + modelData : qsTr("App name")
                        placeholderText: modelData
                        text: page.displayName(modelData)
                        inputMethodHints: Qt.ImhNoPredictiveText
                        EnterKey.iconSource: "image://theme/icon-m-enter-close"
                        EnterKey.onClicked: focus = false
                        onActiveFocusChanged: if (!activeFocus) page.setDisplayName(modelData, text)
                    }

                    ComboBox {
                    label: qsTr("Symbol")
                    currentIndex: Math.max(0, page.iconChoices.indexOf(page.appIcon(modelData)))
                    menu: ContextMenu {
                        Repeater {
                            model: page.iconChoices
                            MenuItem {
                                text: modelData === "none" ? qsTr("Don't show") : modelData.replace("icon-m-", "").replace(/-/g, " ")
                                Icon {
                                    anchors { right: parent.right; rightMargin: Theme.horizontalPageMargin; verticalCenter: parent.verticalCenter }
                                    source: modelData === "none" ? "" : "image://theme/" + modelData
                                    width: Theme.iconSizeSmall; height: width
                                }
                            }
                        }
                    }
                    onCurrentIndexChanged: {
                        var icon = page.iconChoices[currentIndex]
                        if (icon !== page.appIcon(modelData)) page.setAppIcon(modelData, icon)
                    }
                    }

                    Item { width: 1; height: Theme.paddingMedium }
                }
            }

            SectionHeader { text: qsTr("About") }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.secondaryColor
                text: qsTr("Replaces the segmented VFD face on the Callback's outer display with plain, readable text. " +
                           "Changes apply immediately; the display itself only lights up while the phone is closed. " +
                           "Switching the face off, or uninstalling the app, restores the original.")
            }

            Item { width: 1; height: Theme.paddingLarge }
        }

        VerticalScrollDecorator { }
    }
}
