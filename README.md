# thinkpad-msi-usbc-workaround

Workaround for a USB-C attach failure between the **Lenovo ThinkPad P14s Gen 7 AMD** and the
**MSI MPG 321URX QD-OLED** monitor.

## The problem

When the laptop is plugged into the monitor via USB-C, there is **no picture** and the laptop
**does not charge**. Only the USB 2.0 link to the monitor's built-in hub comes up, so a keyboard
and mouse attached to the monitor still work. The ThinkPad's USB-C controller never registers the
monitor as a Type-C partner, so neither a Power Delivery contract nor DisplayPort Alt Mode is
established.

- It happens **on every physical plug-in**, on both ports, in both plug orientations and with
  every cable tried (including a USB-IF certified USB4 cable).
- Once the connection is up, it survives reboots, suspend/resume and KVM switching.
- **Manual fix:** in the monitor's OSD, switch "USB-PD Charge" off and on again.
- A MacBook Pro (M1) and an iPad mini (OLED) work fine with the same monitor and cable.

The full analysis is in [docs/bugreport-usbc-pd.md](docs/bugreport-usbc-pd.md), written to be
passed on to Lenovo and MSI.

## How the workaround works

The monitor exposes a vendor-specific USB HID interface (USB ID `1462:3fa4`), which MSI's
"Gaming Intelligence" software uses to change monitor settings. This interface is
**reachable even in the failure state**. `msi-pd` uses it to switch "USB-PD Charge" off and on,
exactly like the OSD.

A udev rule starts a small systemd service whenever the monitor is plugged in. The service waits
5 seconds, then checks whether a DisplayPort Alt Mode is active. **Only if it is not**, it cycles
PD charging once. Picture and charging are back after roughly 7–10 seconds. If the connection
came up normally, the service does nothing. A 60-second cooldown prevents loops.

## Requirements

- Linux with systemd and udev
- `python3` (standard library only)
- Kernel modules `ucsi_acpi` and `typec_displayport`, so that `/sys/class/typec/` exists. Check
  with `ls /sys/class/typec/`. Current distributions load them by default.
- An MSI MPG 321URX QD-OLED. Other MSI monitors have a different USB ID and possibly different
  registers, see [docs/protocol.md](docs/protocol.md).

## Installation

```sh
git clone <repo-url> thinkpad-msi-usbc-workaround
cd thinkpad-msi-usbc-workaround
sudo ./install.sh
```

This installs:

| File | Purpose |
|---|---|
| `/usr/local/bin/msi-pd` | the tool |
| `/etc/systemd/system/msi-pd-auto.service` | started on plug-in; checks the connection and cycles PD charging if needed |
| `/etc/udev/rules.d/61-msi-monitor-hidraw.rules` | gives the logged-in user access to the HID interface (`uaccess`), so `msi-pd` works without sudo |
| `/etc/udev/rules.d/62-msi-pd-auto.rules` | starts the service as soon as the monitor is detected |

No reboot is needed.

## Testing

1. In normal operation, `msi-pd status` should print `pd_charge=on signal_hz=60 dp_altmode=yes`
   (the Hz value depends on the refresh rate).
2. Unplug the cable and plug it back in. Picture and charging should come back within about
   10 seconds.
3. The log shows what happened:
   ```sh
   journalctl -u msi-pd-auto --since "5 min ago"
   ```
   When the failure was detected, it contains `auto: no DisplayPort Alt Mode -> cycling PD charge`.

## Manual use

```sh
msi-pd status   # PD state, refresh rate (0 = no signal), DP Alt Mode yes/no
msi-pd cycle    # PD charging off and on again
msi-pd off      # PD charging off (note: the laptop then stops charging from the monitor)
msi-pd on       # PD charging on
```

## Uninstall

```sh
sudo ./uninstall.sh
```

## Limitations

- Only USB ID `1462:3fa4` (MPG 321URX QD-OLED) is matched. For other models, adjust `VID_PID` in
  `msi-pd` and the IDs in the udev rules. Whether the registers are the same has not been checked.
- If the monitor is switched to another input while the laptop is still attached to its USB hub,
  the service fires as well. This is harmless: PD charging is just switched off and on briefly.
- The MSI protocol was taken from a USB capture, not from MSI documentation. `msi-pd` only reads
  and writes the PD register `008A0` and reads the signal register `00170`. Do not write other
  registers blindly: the monitor firmware does not check whether a register exists or may be
  written.

## How this was found

See [docs/protocol.md](docs/protocol.md): DDC/CI, a scan of the MSI HID registers, and a capture
of Gaming Intelligence.
