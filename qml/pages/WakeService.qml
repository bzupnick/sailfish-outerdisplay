import QtQuick 2.0
import Nemo.DBus 2.0

// Controls the outerdisplay-wake user service through systemd's session bus API.
QtObject {
    id: svc

    readonly property string unit: "outerdisplay-wake.service"
    property bool running: false
    property bool enabledAtBoot: false
    property bool busy: false

    property var systemd: DBusInterface {
        bus: DBus.SessionBus
        service: "org.freedesktop.systemd1"
        path: "/org/freedesktop/systemd1"
        iface: "org.freedesktop.systemd1.Manager"
    }

    function refresh() {
        systemd.typedCall("ListUnitsByNames", [{ "type": "as", "value": [unit] }],
            function (r) { if (r && r.length > 0) running = (r[0][3] === "active" || r[0][3] === "activating") },
            function () {})
        systemd.typedCall("GetUnitFileState", [{ "type": "s", "value": unit }],
            function (r) { enabledAtBoot = (r === "enabled" || r === "linked") },
            function () { enabledAtBoot = false })
    }

    function setOn(on) {
        busy = true
        var done = function () { systemd.call("Reload", [], function () { busy = false; refresh() }, function () { busy = false; refresh() }) }
        if (on) {
            systemd.typedCall("EnableUnitFiles",
                [{ "type": "as", "value": [unit] }, { "type": "b", "value": false }, { "type": "b", "value": true }],
                function () {
                    systemd.typedCall("StartUnit", [{ "type": "s", "value": unit }, { "type": "s", "value": "replace" }], done, done)
                }, function () { busy = false; refresh() })
        } else {
            systemd.typedCall("StopUnit", [{ "type": "s", "value": unit }, { "type": "s", "value": "replace" }],
                function () {
                    systemd.typedCall("DisableUnitFiles", [{ "type": "as", "value": [unit] }, { "type": "b", "value": false }], done, done)
                }, function () { busy = false; refresh() })
        }
    }

    property Timer poll: Timer { interval: 4000; running: true; repeat: true; onTriggered: svc.refresh() }
    Component.onCompleted: refresh()
}
