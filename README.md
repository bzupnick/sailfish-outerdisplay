# Outer Display for the Commodore Callback 8020

A readable face for the Callback's outer (flip) display, and a small app to
switch it on and configure it.

The stock face draws the clock, date, battery and caller ID in a segmented
VFD-style font that is hard to read. This replaces it with plain text:

* signal bars and battery (with a charging bolt), top row
* the date and a large clock, with AM/PM in 12-hour mode
* a row of notification symbols with counts, grouped per app, missed calls
  first; each app's symbol can be chosen, or hidden
* caller name and number while a call rings, with US numbers shown as
  (555) 123-4567

## How it works

Sailfish's home screen (lipstick) renders the outer display offscreen from the
QML file named by the `/desktop/lipstick-jolla-home/aux_display_view` setting.
This package installs its own face file and the app points that setting at it.
Nothing runs as root at runtime and nothing in the system is modified.
Switching the face off, or removing the package, restores the original.

Each release installs the face under its own versioned directory, because
lipstick caches QML by path; the package's install step moves the setting to
the new file.

## Install

1. Settings → Untrusted software → allow.
2. Copy the RPM from the [latest release](https://github.com/bzupnick/sailfish-outerdisplay/releases/latest)
   to the phone (USB in MTP mode, Bluetooth, or scp) and open it from
   Settings → Storage, or run `devel-su pkcon install-local -y <file>` in the
   terminal.
3. Open **Outer Display**, switch on *Use readable face*, close the phone.

Options (colour, font, clock size, date, notification counts, battery
percentage, number formatting, per-app symbols and names) apply immediately.
The app shows a live preview at double size, with a sample incoming call.

## Build

    ./build.sh          # Sailfish Platform SDK via Docker
    ./build.sh local    # rpmbuild from Homebrew

Produces `build/RPMS/noarch/outerdisplay-<ver>-1.noarch.rpm`.

## Notes for other flip phones

The face is 128×160 and assumes the Callback's lipstick feeder, which sets
`lit`, `ringing`, `callerNumber` and `callerName` on the loaded item. Another
Sailfish device with an aux display driven the same way should work with a
different size in `face/ClearFace.qml`.
