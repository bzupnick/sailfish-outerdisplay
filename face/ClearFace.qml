import QtQuick 2.6
import Nemo.Configuration 1.0
import Nemo.Time 1.0
import org.nemomobile.systemsettings 1.0
import QOfono 0.2
import Sailfish.Policy 1.0
import Sailfish.Telephony 1.0
import Nemo.DBus 2.0

// A readable face for the Callback 8020 outer display (128 x 160).
// Lipstick loads this file by the /desktop/lipstick-jolla-home/aux_display_view
// dconf key and sets lit, ringing, callerNumber and callerName. Options live
// under /apps/outerdisplay/ and are written by the Outer Display app.
Rectangle {
    id: face

    property bool lit
    property bool ringing
    property string callerNumber
    property string callerName
    // Set by the app's preview instead of lipstick's notification list.
    property var previewCounts: null
    // Set by the app's preview instead of a real media player: {title, artist, status}
    property var previewMedia: null

    ConfigurationValue { id: optShowDate;      key: "/apps/outerdisplay/show_date";          defaultValue: true }
    ConfigurationValue { id: optShowNotifs;    key: "/apps/outerdisplay/show_notifications"; defaultValue: true }
    ConfigurationValue { id: optShowPercent;   key: "/apps/outerdisplay/show_battery_percent"; defaultValue: true }
    ConfigurationValue { id: optPrettyNumbers; key: "/apps/outerdisplay/pretty_numbers";     defaultValue: true }
    ConfigurationValue { id: optFont;          key: "/apps/outerdisplay/font";               defaultValue: "DejaVu Sans" }
    ConfigurationValue { id: optClockSize;     key: "/apps/outerdisplay/clock_size";         defaultValue: 46 }
    ConfigurationValue { id: optShowMedia;     key: "/apps/outerdisplay/show_media";         defaultValue: true }
    // JSON object: app name -> theme icon name, written by the app.
    ConfigurationValue { id: optAppIcons;      key: "/apps/outerdisplay/app_icons";          defaultValue: "{}" }
    // JSON object: app name -> {category, appIcon}, written here for the app's mapping page.
    ConfigurationValue { id: seenApps;         key: "/apps/outerdisplay/seen_apps";          defaultValue: "{}" }

    readonly property var iconMap: {
        try { return JSON.parse(optAppIcons.value || "{}") } catch (e) { return {} }
    }

    function defaultIcon(name, category, appIcon) {
        var c = category.toLowerCase(), a = appIcon.toLowerCase(), n = name.toLowerCase()
        if (c.indexOf("x-nemo.call.missed") === 0 || a.indexOf("missed-call") >= 0 || n.indexOf("missed call") >= 0) return "icon-m-missed-call"
        if (c.indexOf("voicemail") >= 0) return "icon-m-voicemail"
        if (c.indexOf("x-nemo.messaging") === 0 || c.indexOf("im.") === 0 || a.indexOf("messaging") >= 0 || a.indexOf("sms") >= 0) return "icon-m-message"
        if (c === "chat" || c.indexOf("chat") >= 0 || c.indexOf("im") === 0) return "icon-m-message"
        if (c.indexOf("email") >= 0 || a.indexOf("email") >= 0 || a.indexOf("mail") >= 0) return "icon-m-mail"
        if (c.indexOf("calendar") >= 0 || a.indexOf("calendar") >= 0) return "icon-m-events"
        if (c.indexOf("alarm") >= 0 || a.indexOf("clock") >= 0) return "icon-m-alarm"
        if (c.indexOf("voicecall") >= 0 || a.indexOf("phone") >= 0 || a.indexOf("call") >= 0) return "icon-m-call"
        return "icon-m-notifications"
    }

    readonly property string fontFamily: optFont.value
    readonly property int clockSize: Math.max(28, Math.min(60, parseInt(optClockSize.value) || 46))

    // Same colour names as Settings > Display > Outer display.
    readonly property var palettes: ({
        "red":    { lit: "#eb0000", dim: "#750000", bg: "#050000" },
        "orange": { lit: "#ff6800", dim: "#612800", bg: "#050200" },
        "yellow": { lit: "#f5c000", dim: "#7a6000", bg: "#050400" },
        "green":  { lit: "#18c418", dim: "#0c620c", bg: "#010401" },
        "blue":   { lit: "#00b4fb", dim: "#005a7d", bg: "#000405" },
        "white":  { lit: "#ffd8a0", dim: "#7f6c50", bg: "#050503" },
        "rainbow":{ lit: "#eb0000", dim: "#750000", bg: "#050000" }
    })
    readonly property var palette: palettes[colorName.value] || palettes["red"]
    readonly property color fg: palette.lit
    readonly property color dimColor: palette.dim

    readonly property int signalBars: {
        var s = networkRegistration.status
        return s === "registered" || s === "roaming"
                ? Math.floor((networkRegistration.strength + 19) / 20) : -1
    }
    readonly property int batteryLevel: Math.min(battery.chargePercentage, 100)
    readonly property bool twelveHour: timeFormat.value === "12"
    readonly property int hour: wallClock.time.getHours()
    readonly property string clockText: {
        var h = twelveHour ? (hour % 12 || 12) : hour
        var m = wallClock.time.getMinutes()
        return (twelveHour || h >= 10 ? "" : "0") + h + ":" + (m < 10 ? "0" : "") + m
    }
    // "+15551234567" -> "(555) 123-4567"; other shapes are shown as typed.
    function prettyNumber(raw) {
        var d = raw.replace(/[^0-9+]/g, "")
        if (d.indexOf("+1") === 0 && d.length === 12)
            d = d.substring(2)
        else if (d.length === 11 && d.charAt(0) === "1")
            d = d.substring(1)
        if (d.length === 10 && d.indexOf("+") < 0)
            return "(" + d.substring(0, 3) + ") " + d.substring(3, 6) + "-" + d.substring(6)
        return raw
    }
    function formatNumber(raw) {
        return (optPrettyNumbers.value === false || optPrettyNumbers.value === "false") ? raw : prettyNumber(raw)
    }

    readonly property string dateText: {
        var days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
        var months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun",
                      "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        var t = wallClock.time
        return days[t.getDay()] + " " + t.getDate() + " " + months[t.getMonth()]
    }

    // Notifications grouped per app (missed calls as their own group), each
    // with its icon from the app's mapping or a default from its category and
    // icon hints, sorted by count. At most three groups fit; extra ones fold
    // into a bell. Recomputed on every list change and whenever the display
    // lights up.
    property var notifGroups: []

    function refreshGroups() {
        if (face.previewCounts) {
            notifGroups = face.previewCounts
            return
        }
        var notifications = notifSource.item
        if (!notifications) {
            notifGroups = []
            return
        }
        var n = notifications.itemCount, map = face.iconMap
        var groups = {}, seen = {}
        for (var i = 0; i < n; ++i) {
            var item = notifications.get(i)
            if (!item)
                continue
            var c = item.category || ""
            if (c.indexOf("x-nemo.system-update") === 0 || c.indexOf("x-nemo.transfer") === 0)
                continue
            var k = Math.max(1, item.itemCount || 1)
            var appIcon = item.appIcon || ""
            var name = item.appName || "Other"
            if (c.indexOf("x-nemo.call.missed") === 0)
                name = "Missed calls"
            var icon = map[name] || face.defaultIcon(name, c, appIcon)
            seen[name] = { category: c, appIcon: appIcon, icon: icon }
            if (icon === "none")   // "Don't show" in the app
                continue
            if (!groups[name])
                groups[name] = { name: name, icon: icon, count: 0 }
            groups[name].count += k
        }
        // Groups that share a symbol merge into one count.
        var byIcon = {}
        for (var g in groups) {
            var grp = groups[g]
            if (!byIcon[grp.icon])
                byIcon[grp.icon] = { name: grp.name, icon: grp.icon, count: 0 }
            else
                byIcon[grp.icon].name += ", " + grp.name
            byIcon[grp.icon].count += grp.count
        }
        var list = []
        for (var ic in byIcon)
            list.push(byIcon[ic])
        // Missed calls first, then by count.
        list.sort(function (a, b) {
            var am = a.icon === "icon-m-missed-call", bm = b.icon === "icon-m-missed-call"
            if (am !== bm) return am ? -1 : 1
            return b.count - a.count || (a.name < b.name ? -1 : 1)
        })
        if (list.length > 3) {
            var rest = 0
            for (var j = 2; j < list.length; ++j)
                rest += list[j].count
            list = list.slice(0, 2).concat([{ name: "More", icon: "icon-m-notifications", count: rest }])
        }
        notifGroups = list
        // Remember the apps for the mapping page; merge so nothing is forgotten.
        var known = {}
        try { known = JSON.parse(seenApps.value || "{}") } catch (e) { known = {} }
        var changed = false
        for (var s in seen) {
            if (!known[s] || known[s].icon !== seen[s].icon || known[s].category !== seen[s].category) {
                known[s] = seen[s]
                changed = true
            }
        }
        if (changed)
            seenApps.value = JSON.stringify(known)
    }

    onLitChanged: refreshGroups()
    onPreviewCountsChanged: refreshGroups()
    onIconMapChanged: refreshGroups()
    Component.onCompleted: refreshGroups()

    Connections {
        target: notifSource.item
        onItemCountChanged: face.refreshGroups()
        onPopulatedChanged: face.refreshGroups()
    }

    // Safety net while lit: item counts inside a grouped notification can
    // change without the list length changing.
    Timer {
        interval: 10000
        repeat: true
        running: face.lit
        onTriggered: face.refreshGroups()
    }

    // --- now playing, from any MPRIS player on the session bus -------------
    // Polled while lit: the list of players, then each one's PlaybackStatus;
    // the first "Playing" wins, else a "Paused" one, else nothing is shown.
    property string mediaTitle: ""
    property string mediaArtist: ""
    property string mediaStatus: ""
    readonly property bool showMedia: (optShowMedia.value !== false && optShowMedia.value !== "false")
                                      && (previewMedia ? previewMedia.status !== "" : mediaStatus !== "")
    readonly property string mediaLine1: previewMedia ? previewMedia.title : mediaTitle
    readonly property string mediaLine2: previewMedia ? previewMedia.artist : mediaArtist
    readonly property string mediaGlyph: (previewMedia ? previewMedia.status : mediaStatus) === "Playing" ? "\u25B6 " : "\u25AE\u25AE "

    DBusInterface {
        id: busDaemon
        bus: DBus.SessionBus
        service: "org.freedesktop.DBus"
        path: "/org/freedesktop/DBus"
        iface: "org.freedesktop.DBus"
    }

    DBusInterface {
        id: player
        bus: DBus.SessionBus
        path: "/org/mpris/MediaPlayer2"
        iface: "org.freedesktop.DBus.Properties"
    }

    function pollMedia() {
        if (face.previewMedia || !(optShowMedia.value !== false && optShowMedia.value !== "false"))
            return
        busDaemon.call("ListNames", [], function (names) {
            var players = []
            for (var i = 0; i < names.length; ++i)
                if (names[i].indexOf("org.mpris.MediaPlayer2.") === 0)
                    players.push(names[i])
            checkPlayer(players, 0, "")
        }, function () { setMedia("", "", "") })
    }

    function checkPlayer(players, i, paused) {
        if (i >= players.length) {
            if (paused !== "")
                fetchMetadata(paused, "Paused")
            else
                setMedia("", "", "")
            return
        }
        player.service = players[i]
        player.call("Get", ["org.mpris.MediaPlayer2.Player", "PlaybackStatus"], function (status) {
            if (status === "Playing")
                fetchMetadata(players[i], "Playing")
            else
                checkPlayer(players, i + 1, (status === "Paused" && paused === "") ? players[i] : paused)
        }, function () { checkPlayer(players, i + 1, paused) })
    }

    function fetchMetadata(service, status) {
        player.service = service
        player.call("Get", ["org.mpris.MediaPlayer2.Player", "Metadata"], function (meta) {
            var title = meta ? (meta["xesam:title"] || "") : ""
            var artist = meta ? meta["xesam:artist"] : ""
            if (artist && artist.length !== undefined && typeof artist !== "string")
                artist = artist.join(", ")
            if (!title && meta && meta["xesam:url"])
                title = decodeURIComponent(String(meta["xesam:url"]).split("/").pop())
            if (!title)
                title = service.replace("org.mpris.MediaPlayer2.", "").replace(/\.instance\d+$/, "")
            setMedia(title, artist || "", status)
        }, function () { setMedia("", "", "") })
    }

    function setMedia(title, artist, status) {
        mediaTitle = title; mediaArtist = artist; mediaStatus = status
    }

    Timer {
        interval: 5000
        repeat: true
        running: face.lit && !face.previewMedia
        triggeredOnStart: true
        onTriggered: face.pollMedia()
    }

    width: 128
    height: 160
    color: palette.bg

    // The lipstick notification model only exists inside lipstick; elsewhere
    // (the app's preview) the Loader fails quietly and counts stay at zero.
    Loader {
        id: notifSource
        active: optShowNotifs.value !== false && optShowNotifs.value !== "false"
        source: "NotifSource.qml"
        onLoaded: face.refreshGroups()
    }

    WallClock {
        id: wallClock
        enabled: face.lit
        updateFrequency: WallClock.Minute
    }

    ConfigurationValue {
        id: colorName
        key: "/desktop/lipstick-jolla-home/aux_display_color"
        defaultValue: "red"
    }

    ConfigurationValue {
        id: timeFormat
        key: "/sailfish/i18n/lc_timeformat24h"
        defaultValue: "24"
    }

    BatteryStatus { id: battery }
    SimManager { id: simManager }
    OfonoNetworkRegistration {
        id: networkRegistration
        modemPath: simManager.activeModem
    }

    // --- status row -------------------------------------------------------

    // Signal bars, bottom-aligned, top left.
    Row {
        x: 6
        y: 6
        spacing: 2
        height: 14

        Repeater {
            model: 5
            Rectangle {
                width: 3
                height: 4 + index * 2.5
                anchors.bottom: parent.bottom
                color: face.signalBars >= index + 1 ? face.fg : face.dimColor
            }
        }
    }

    Text {
        x: 6
        y: 4
        visible: face.signalBars < 0
        text: "no net"
        color: face.dimColor
        font.family: face.fontFamily
        font.pixelSize: 11
        renderType: Text.NativeRendering
    }

    // Privacy switch indicator, centred in the status row.
    Image {
        x: 56
        y: 4
        width: 16
        height: 16
        visible: AccessPolicy.privacyModeActive
        source: visible ? "image://theme/icon-m-incognito?" + face.fg : ""
        sourceSize: Qt.size(width, height)
    }

    // Battery: percentage and a small icon, top right.
    Text {
        id: batteryText
        anchors.right: batteryIcon.left
        anchors.rightMargin: 4
        y: 3
        visible: optShowPercent.value !== false && optShowPercent.value !== "false"
        text: face.batteryLevel < 0 ? "--" : face.batteryLevel + "%"
        color: face.fg
        font.family: face.fontFamily
        font.pixelSize: 14
        font.bold: true
        renderType: Text.NativeRendering
    }

    Item {
        id: batteryIcon
        anchors.right: parent.right
        anchors.rightMargin: 6
        y: 6
        width: 22
        height: 11

        Rectangle {
            width: 19
            height: 11
            radius: 2
            color: "transparent"
            border.color: face.fg
            border.width: 1

            Rectangle {
                x: 2
                y: 2
                width: Math.max(1, Math.round(15 * Math.max(0, face.batteryLevel) / 100))
                height: 7
                color: face.fg
            }
        }
        Rectangle {
            x: 19
            y: 3
            width: 3
            height: 5
            color: face.fg
        }

        // Lightning bolt while a charger is connected, drawn over the fill in
        // the background colour with a lit outline so it reads at any level.
        Canvas {
            id: bolt
            x: 5
            y: -1
            width: 9
            height: 13
            visible: battery.chargerStatus === BatteryStatus.Connected
            onVisibleChanged: requestPaint()
            Connections { target: face; onFgChanged: bolt.requestPaint() }
            onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                ctx.beginPath()
                ctx.moveTo(5.5, 0); ctx.lineTo(1, 7); ctx.lineTo(4.5, 7)
                ctx.lineTo(3.5, 13); ctx.lineTo(8, 5.5); ctx.lineTo(4.8, 5.5)
                ctx.closePath()
                ctx.fillStyle = face.palette.bg
                ctx.fill()
                ctx.lineWidth = 1.2
                ctx.strokeStyle = face.fg
                ctx.stroke()
            }
        }
    }

    Rectangle {
        x: 6
        y: 24
        width: parent.width - 12
        height: 1
        color: face.dimColor
    }

    // --- clock view -------------------------------------------------------

    Item {
        anchors.fill: parent
        visible: !face.ringing

        // Now playing takes the date's slot: title, then artist. Long lines
        // scroll slowly while the display is lit.
        Column {
            x: 6
            y: 31
            width: parent.width - 12
            spacing: 0
            visible: face.showMedia

            ScrollText {
                width: parent.width
                active: face.lit && face.showMedia
                text: face.mediaGlyph + face.mediaLine1
                color: face.fg
                font.family: face.fontFamily
                font.pixelSize: 13
                font.bold: true
                renderType: Text.NativeRendering
            }

            ScrollText {
                width: parent.width
                active: face.lit && face.showMedia
                visible: text !== ""
                text: face.mediaLine2
                color: face.fg
                font.family: face.fontFamily
                font.pixelSize: 11
                renderType: Text.NativeRendering
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 34
            visible: (optShowDate.value !== false && optShowDate.value !== "false") && !face.showMedia
            text: face.dateText
            color: face.fg
            font.family: face.fontFamily
            font.pixelSize: 17
            renderType: Text.NativeRendering
        }

        Text {
            id: clock
            anchors.horizontalCenter: parent.horizontalCenter
            y: 60 + (46 - face.clockSize) / 2
            text: face.clockText
            color: face.fg
            font.family: face.fontFamily
            font.pixelSize: face.clockSize
            font.bold: true
            renderType: Text.NativeRendering
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 120
            visible: face.twelveHour
            text: face.hour < 12 ? "AM" : "PM"
            color: face.fg
            font.family: face.fontFamily
            font.pixelSize: 15
            renderType: Text.NativeRendering
        }
    }

    // --- notification row -------------------------------------------------

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 136
        spacing: 10
        visible: !face.ringing && (optShowNotifs.value !== false && optShowNotifs.value !== "false")

        Repeater {
            model: face.notifGroups

            Row {
                spacing: 3

                Image {
                    width: 18
                    height: 18
                    source: "image://theme/" + modelData.icon + "?" + face.fg
                    sourceSize: Qt.size(width, height)
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.count > 99 ? "99+" : modelData.count
                    color: face.fg
                    font.family: face.fontFamily
                    font.pixelSize: 14
                    font.bold: true
                    renderType: Text.NativeRendering
                }
            }
        }
    }

    // --- incoming call ----------------------------------------------------

    Column {
        x: 6
        y: 34
        width: parent.width - 12
        spacing: 6
        visible: face.ringing

        Text {
            width: parent.width
            text: "Incoming call"
            color: face.dimColor
            font.family: face.fontFamily
            font.pixelSize: 13
            renderType: Text.NativeRendering
        }

        Text {
            width: parent.width
            text: face.callerName !== "" ? face.callerName : "Unknown"
            color: face.fg
            font.family: face.fontFamily
            font.pixelSize: 20
            font.bold: true
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
            renderType: Text.NativeRendering
        }

        Text {
            width: parent.width
            text: face.callerNumber !== "" ? face.formatNumber(face.callerNumber) : "Withheld number"
            color: face.fg
            font.family: face.fontFamily
            font.pixelSize: 14
            minimumPixelSize: 9
            fontSizeMode: Text.HorizontalFit
            maximumLineCount: 1
            renderType: Text.NativeRendering
        }
    }
}
