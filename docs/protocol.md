# MSI monitor HID protocol (MPG 321URX QD-OLED)

Notes on how "USB-PD Charge" was found to be controllable from software, and what is known about
the protocol.

## Interface

- USB device `1462:3fa4` "MSI Monitor MPG 321URXW QD-OLED", interface 0, HID, Linux driver
  `hid-generic`, shows up as `/dev/hidrawN`
- 64-byte reports, report ID `0x01`
- The protocol was reverse-engineered by the [msigd](https://github.com/couriersud/msigd)
  project. [msikvm](https://github.com/dkvdm/msikvm) uses the same format.

## Command format

Every command is ASCII text, starting with `\x01` (which doubles as the report ID) and ending
with `\r`, padded with zeros to 64 bytes:

| Direction | Format | Example |
|---|---|---|
| Read | `\x01` `58` `<register, 5 chars>` `\r` | `\x015800400\r` |
| Reply | `\x01` `5b` `<register>` `<value, 3 chars>` `\r` | `\x015b00400025\r` → brightness 25 |
| Write | `\x01` `5b` `<register>` `<value, 3 chars>` `\r` | `\x015b00400030\r` |
| Acknowledge | `\x01` `5600+` `\r` | |
| Unknown register | `\x01` `56006` `\r` | |

Register addresses are **not purely numeric**: some contain letters, e.g. `002A0` or `008A0`.
A scan that only queries `00000`–`99999` will miss them.

## Known registers

| Register | Meaning | Values | Source |
|---|---|---|---|
| `008A0` | **Type-C PD Charge** | `000` off, `001` on | Gaming Intelligence capture, tested |
| `00170` | current refresh rate | `060` at 60 Hz, `000` without signal | failure state vs. normal operation |
| `00400` | brightness | `000`–`100` | matches DDC VCP `0x10`, tested |
| `00410` | contrast | `000`–`100` | matches DDC VCP `0x12` |
| `00500` | input source | according to msikvm `002` = DP, `003` = USB-C | not tested |
| `00150` | probably firmware version | `V23` | read only |
| `00110` | unknown; Gaming Intelligence polls it every second | always `000` | **not** PD Charge; writes are not acknowledged |
| `00100` | unknown | `001` | writing `000` is acknowledged but has no visible effect |

## How the PD register was found

1. **DDC/CI:** `ddcutil getvcp scan` with PD Charge off and on. No VCP code changes, so PD Charge
   is not accessible via DDC.
2. **HID register scan:** all numeric registers `00000`–`02999` read with PD off and on.
   58 registers respond, none of them changes.
3. **Capture:** Gaming Intelligence on Windows (monitor attached to a desktop via USB-B), captured
   with Wireshark + USBPcap while toggling PD Charge off and on in GI:
   ```
   2.587s OUT 5b008A0000   -> IN 5600+   (PD off)
   4.796s OUT 5b008A0001   -> IN 5600+   (PD on)
   9.590s OUT 5b00400017   -> IN 5600+   (brightness 17, as a control)
   ```
   Before each write, GI reads a fixed set of registers (`00190 00120 00280 002D0 00500 00600
   002A0`). This is not needed for the switch itself.
4. **Test on the ThinkPad in the failure state:** `5b008A0000`, wait 2 s, `5b008A0001`. After
   about 2 seconds the USB-C partner appears, PD negotiates 20 V / 4.5 A and DisplayPort Alt Mode
   is active. The monitor's USB hub stays connected throughout.

## Warning

The firmware does not check whether a register exists or may be written. According to the msigd
developers, wrong writes can render a monitor permanently unusable. Only read unknown registers.
