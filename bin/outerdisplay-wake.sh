#!/bin/sh
# Outer Display wake listener.
#
# A single press of the Callback's multifunction button (key 194, F24, on the
# "st_keys" input device) while the phone is closed lights the outer display
# for a few seconds via shimmer. The power manager refuses "display on" with
# the lid shut, so shimmer's own power call is the only user-space way in.
# If another press or a long press follows (double tap = camera, hold = SOS)
# the display is left to lipstick/shimmer and never switched off by us.
# Runs as the device user; needs the "input" group, which the user has.

KEYCODE=00c2                 # 194 = KEY_F24
S=org.sailfishos.shimmer; P=/org/sailfishos/shimmer
export DBUS_SESSION_BUS_ADDRESS="${DBUS_SESSION_BUS_ADDRESS:-unix:path=${XDG_RUNTIME_DIR:-/run/user/100000}/dbus/user_bus_socket}"
DATA="$HOME/.local/share/outerdisplay"; mkdir -p "$DATA"
FIFO="$DATA/keys.fifo"

LOGFILE="$DATA/wake.log"
log() {
    logger -t outerdisplay-wake "$*" 2>/dev/null
    echo "$(date '+%H:%M:%S') $*" >> "$LOGFILE"
    [ "$(wc -l < "$LOGFILE")" -gt 400 ] && { tail -n 200 "$LOGFILE" > "$LOGFILE.tmp" && mv "$LOGFILE.tmp" "$LOGFILE"; }
}
trace() { echo "$(date '+%H:%M:%S') $*" >> "$LOGFILE"; }
setting() { dconf read "/apps/outerdisplay/$1" 2>/dev/null | sed "s/^'//; s/'\$//"; }
lit_seconds() { v=$(setting wake_seconds); case "$v" in ''|*[!0-9]*) echo 8 ;; *) echo "$v" ;; esac; }
mce() { dbus-send --system --print-reply --reply-timeout=3000 --dest=com.nokia.mce /com/nokia/mce/request "com.nokia.mce.request.$1" "$2" 2>/dev/null; }
shimmer() { busctl --system call $S $P $S "$@" >/dev/null 2>&1; }

# Find the keys device by name.
DEV=""
for e in /sys/class/input/event*; do
    [ "$(cat "$e/device/name" 2>/dev/null)" = "st_keys" ] && DEV="/dev/input/$(basename "$e")"
done
[ -r "$DEV" ] || { log "no readable st_keys device"; sleep 30; exit 1; }

lid=$(mce get_lid_sensor_filtered_state | grep -oE '"[a-z]+"' | tr -d '"')
[ -z "$lid" ] && lid=open
log "listening on $DEV (lid $lid)"

rm -f "$FIFO"; mkfifo "$FIFO" || exit 1
exec 3<> "$FIFO"
( while :; do dd if="$DEV" bs=24 count=1 2>/dev/null | od -An -tx1 -w24 -v; done ) >&3 &
reader=$!
trap 'kill $reader $timer 2>/dev/null; rm -f "$FIFO" "$GESTURE"; exit 0' TERM INT

parse() {   # sets type code value from one od line
    set -- $1
    type="${18}${17}"; code="${20}${19}"; value="${24}${23}${22}${21}"
}

KEEPALIVE="$(dirname "$0")/outerdisplay-keepalive"
now_cs() { awk '{ printf "%d", $1 * 100 }' /proc/uptime; }   # uptime in centiseconds
press_at=0
GESTURE="$DATA/gesture"
timer=""

# Called in the background after a press: keeps the phone awake, waits the
# configured time, and powers the panel off unless a button gesture happened.
lit_window() {
    secs=$1
    "$KEEPALIVE" $((secs + 3)) &
    ka=$!
    sleep "$secs"
    if [ -f "$GESTURE" ]; then
        log "button gesture while lit; leaving the display alone"
    else
        shimmer SetPower b false
        log "outer display off"
    fi
    rm -f "$GESTURE"
    wait $ka 2>/dev/null
}

while read -r line <&3; do
    parse "$line"
    [ "$type" != "0000" ] && trace "event type=$type code=$code value=$value lid=$lid timer=${timer:-none}"
    case "$type" in
        0005)
            [ "$code" = "0000" ] || continue
            if [ "$value" = "00000001" ]; then lid=closed; else lid=open; fi
            # Opening the phone, or closing it again, ends anything we lit.
            if [ -n "$timer" ] && kill -0 "$timer" 2>/dev/null; then
                kill "$timer" 2>/dev/null; wait "$timer" 2>/dev/null; timer=""
                rm -f "$GESTURE"
                shimmer SetPower b false
                log "lid changed; outer display off"
            fi
            ;;
        0001)
            [ "$code" = "$KEYCODE" ] || continue
            if [ "$value" = "00000000" ]; then
                # Release: a hold longer than 0.6 s is a long-press gesture (SOS).
                held=$(( $(now_cs) - press_at ))
                trace "release after ${held}cs"
                # Only a clear hold (1 s+; SOS needs 1.5 s) counts as a gesture.
                if [ "$held" -ge 100 ] && [ -n "$timer" ] && kill -0 "$timer" 2>/dev/null; then
                    touch "$GESTURE"; trace "long press -> gesture"
                fi
                continue
            fi
            [ "$value" = "00000001" ] || continue       # act on press (ignore autorepeat)
            press_at=$(now_cs)
            if [ -n "$timer" ] && kill -0 "$timer" 2>/dev/null; then
                # A second press while lit is a double tap (camera): leave the display alone.
                touch "$GESTURE"; trace "second press -> gesture"
                continue
            fi
            [ "$lid" = "closed" ] || continue
            rm -f "$GESTURE"
            view=$(dconf read /desktop/lipstick-jolla-home/aux_display_view 2>/dev/null | sed "s/^'//; s/'\$//")
            shimmer SetPower b true
            [ -n "$view" ] && shimmer UpdateDisplay s "$view"
            secs=$(lit_seconds)
            log "lit outer display for ${secs}s"
            lit_window "$secs" &
            timer=$!
            ;;
    esac
done
