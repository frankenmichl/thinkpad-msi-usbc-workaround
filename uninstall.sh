#!/bin/sh
# Remove everything install.sh put in place. Run as root: sudo ./uninstall.sh
set -e
[ "$(id -u)" -eq 0 ] || { echo "please run as root: sudo $0" >&2; exit 1; }
rm -f /usr/local/bin/msi-pd \
      /etc/systemd/system/msi-pd-auto.service \
      /etc/udev/rules.d/61-msi-monitor-hidraw.rules \
      /etc/udev/rules.d/62-msi-pd-auto.rules \
      /run/msi-pd.last
systemctl daemon-reload
udevadm control --reload
echo "removed."
