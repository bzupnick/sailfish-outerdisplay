Name:       outerdisplay
Summary:    Readable face for the Commodore Callback outer display
Version:    0.5.4
Release:    1
License:    MIT
URL:        https://github.com/bzupnick/sailfish-outerdisplay
Source0:    %{name}-%{version}.tar.gz
BuildRequires: pkgconfig(dbus-1)
Requires:   sailfishsilica-qt5 >= 0.10.9
Requires:   libsailfishapp
Requires:   nemo-qml-plugin-configuration-qt5
Requires:   nemo-qml-plugin-dbus-qt5
Requires:   dbus
Requires:   systemd
Requires:   dconf

%description
Replaces the segmented VFD face on the Commodore Callback 8020's outer
display with plain, readable text: signal, battery, date, a large clock,
notification counts and caller ID. A small Silica app switches it on and
off and holds the options. Nothing runs as root; lipstick renders the face
itself from the /desktop/lipstick-jolla-home/aux_display_view setting.

%prep
%setup -q

%build
gcc -O2 -Wall -o outerdisplay-keepalive src/outerdisplay-keepalive.c $(pkg-config --cflags --libs dbus-1)

%install
rm -rf %{buildroot}
install -d %{buildroot}%{_datadir}/%{name}/face/%{version}
install -d %{buildroot}%{_datadir}/%{name}/qml/pages
install -d %{buildroot}%{_datadir}/applications
install -d %{buildroot}%{_datadir}/%{name}/bin
install -d %{buildroot}%{_userunitdir}
install -m 755 bin/outerdisplay-wake.sh %{buildroot}%{_datadir}/%{name}/bin/
install -m 755 outerdisplay-keepalive %{buildroot}%{_datadir}/%{name}/bin/
install -m 644 systemd/outerdisplay-wake.service %{buildroot}%{_userunitdir}/
# Each version gets its own directory: lipstick caches QML by URL, so a face
# at an unchanged path would keep showing the old version until a reboot.
install -m 644 face/*.qml %{buildroot}%{_datadir}/%{name}/face/%{version}/
printf '.pragma library\nvar facePath = "%{_datadir}/%{name}/face/%{version}/ClearFace.qml"\n' > %{buildroot}%{_datadir}/%{name}/qml/pages/Version.js
install -m 644 qml/outerdisplay.qml %{buildroot}%{_datadir}/%{name}/qml/
install -m 644 qml/pages/*.qml %{buildroot}%{_datadir}/%{name}/qml/pages/
install -m 644 outerdisplay.desktop %{buildroot}%{_datadir}/applications/
for s in 86 108 128 172; do
  install -d %{buildroot}%{_datadir}/icons/hicolor/${s}x${s}/apps
  install -m 644 icons/outerdisplay-$s.png %{buildroot}%{_datadir}/icons/hicolor/${s}x${s}/apps/%{name}.png
done

# After install or upgrade: if the outer display already shows one of our
# faces, point it at this version's file (lipstick caches QML by URL, so the
# path must change for the new face to load). Runs as root; act as the device
# user on its session bus.
%post
u=$(getent passwd 100000 | cut -d: -f1)
[ -n "$u" ] && su -s /bin/sh "$u" -c '
  export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/100000/dbus/user_bus_socket
  cur=$(dconf read /desktop/lipstick-jolla-home/aux_display_view 2>/dev/null)
  case "$cur" in *"/usr/share/outerdisplay/"*)
    dconf write /desktop/lipstick-jolla-home/aux_display_view "'"'"'%{_datadir}/%{name}/face/%{version}/ClearFace.qml'"'"'" ;;
  esac' || :

# On removal (not upgrade), hand the outer display back to the stock face if
# it still points at ours. Runs as root, so act as the device user on its bus.
%preun
if [ "$1" -eq 0 ]; then
  u=$(getent passwd 100000 | cut -d: -f1)
  [ -n "$u" ] && su -s /bin/sh "$u" -c '
    export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/100000/dbus/user_bus_socket
    cur=$(dconf read /desktop/lipstick-jolla-home/aux_display_view 2>/dev/null)
    case "$cur" in *"/usr/share/outerdisplay/"*)
      dconf write /desktop/lipstick-jolla-home/aux_display_view "'"'"'/usr/share/feature-commodore/auxdisplay/AuxDisplay.qml'"'"'" ;;
    esac
    dconf reset -f /apps/outerdisplay/ 2>/dev/null
    export XDG_RUNTIME_DIR=/run/user/100000
    systemctl --user disable --now outerdisplay-wake.service 2>/dev/null' || :
fi

%files
%defattr(-,root,root,-)
%{_datadir}/%{name}
%{_datadir}/applications/%{name}.desktop
%{_datadir}/icons/hicolor/*/apps/%{name}.png
%{_userunitdir}/outerdisplay-wake.service
