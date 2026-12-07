#!/bin/sh
# Install msi-pd and the plug-in automation. Run as root: sudo ./install.sh
set -e
[ "$(id -u)" -eq 0 ] || { echo "please run as root: sudo $0" >&2; exit 1; }
D=$(cd "$(dirname "$0")" && pwd)
install -m 0755 "$D/msi-pd" /usr/local/bin/msi-pd
install -m 0644 "$D/systemd/msi-pd-auto.service" /etc/systemd/system/msi-pd-auto.service
install -m 0644 "$D/udev/61-msi-monitor-hidraw.rules" /etc/udev/rules.d/61-msi-monitor-hidraw.rules
install -m 0644 "$D/udev/62-msi-pd-auto.rules" /etc/udev/rules.d/62-msi-pd-auto.rules
systemctl daemon-reload
udevadm control --reload
udevadm trigger --subsystem-match=hidraw --action=change
echo "installed. Test: msi-pd status   Log: journalctl -u msi-pd-auto"
