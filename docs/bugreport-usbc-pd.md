# ThinkPad P14s Gen 7 AMD + MSI MPG 321URX QD-OLED: no USB-C PD / DP Alt Mode on plug-in

## Summary
When the MSI MPG 321URX QD-OLED is connected to the ThinkPad P14s Gen 7 AMD via a single USB-C cable,
the connection comes up as **USB 2.0 only**: no Power Delivery contract (laptop does not charge) and
no DisplayPort Alt Mode (no picture). The issue is 100 % reproducible on every plug-in.

Toggling **"USB-PD Charge" off and on in the monitor OSD** immediately fixes it: the laptop then
negotiates 20 V / 4.5 A and DisplayPort Alt Mode comes up.

The same monitor and cable work without any issue on a MacBook Pro (M1) and an iPad mini (OLED).

## Environment
- Laptop: Lenovo ThinkPad P14s Gen 7 AMD (machine type 21X1, model 21X1S1MW00), BIOS R38ET28W (1.08, 2026-09-29), EC 1.6 — fwupd reports no newer firmware
- Monitor: MSI MPG 321URX QD-OLED (USB ID 1462:3fa4), latest firmware installed
- OS: openSUSE Tumbleweed, Linux 7.3.7 (ucsi_acpi, typec_displayport and thunderbolt loaded).
  The laptop was shipped by Lenovo with Ubuntu preinstalled (Linux-certified configuration); it never ran Windows.

**Trigger is specifically the physical cable attach.** Once the connection is up (after the OSD
workaround), it survives laptop reboots, suspend/resume and switching the monitor's KVM — it keeps
working. Only unplugging and re-plugging the cable reproduces the failure, every time.

## Ruled out
- Both USB-C ports on the laptop (both fail)
- Plug orientation (both fail)
- Cables: Thunderbolt 3 cable and a USB-IF certified USB4 cable (both fail)
- Laptop reboot, suspend/resume (no change)
- Switching monitor inputs (no change)
- Linux side: re-binding the ucsi_acpi driver (PPM reset) does not trigger a new attach

## Observations (via UCSI / sysfs)
Failure state after plug-in:
- The monitor's internal USB 2.0 hub enumerates normally (keyboard, mouse etc. behind it work)
- `/sys/class/typec/port1`: **no partner registered**, `power_operation_mode = default`
- AC adapter offline, all DP connectors disconnected

After toggling "USB-PD Charge" off/on in the OSD:
1. monitor drops its USB hub (PD off)
2. `port1-partner` appears (PD on)
3. PD contract established: `ucsi-source-psy` 20 V / 4.5 A, AC online
4. DisplayPort Alt Mode (SVID 0xFF01, VDO 0x00140045) becomes active, DP output connected

So the laptop's USB-C/PD controller does not register the monitor as a Type-C partner on the
initial attach, but handles a re-attach triggered by the monitor correctly.

## Expected
PD contract and DisplayPort Alt Mode should be established on the initial plug-in, as with other hosts.

## Workaround
The OSD toggle can be automated: the monitor's vendor HID interface (USB 1462:3fa4) is reachable even in
the failure state. Writing "USB-PD Charge" off and on via that interface (register 008A0, 000 → 001,
same commands MSI Gaming Intelligence sends) triggers a re-attach, after which PD and DP Alt Mode come up.
A udev rule now does this automatically on every plug-in. This confirms that a fresh attach initiated
by the monitor succeeds, while the initial attach on cable insertion does not.

The workaround (tool, udev rule, systemd unit) and the protocol notes are published at
https://github.com/frankenmichl/thinkpad-msi-usbc-workaround
