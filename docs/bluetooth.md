# ELK-BLEDOM Bluetooth protocol

[Lumi](../README.md) scans for Bluetooth Low Energy names beginning with `ELK-BLEDOM`, ignoring case and surrounding whitespace. The tested controller advertises the HID service (`1812`), so filtering the scan by the lighting service would miss it.

After connecting, Lumi discovers service **`FFF0`** and writes to characteristic **`FFF3`**. It uses Write Without Response when available. The controller doesn't report its current light state, so Lumi displays the last known setting. A log entry records a write attempt, not confirmation from the strip.

## Check a controller

Open **Settings → Strip Lab & packet log** on iPhone. Try **Power ON**, **Red** and **Power OFF**. These three commands were verified on hardware. If the colours look wrong, try **Green** and **Blue** separately and check the channel swap and white balance settings.

The simulator produces the same packet log. It can verify encoding, but only a physical strip can confirm which commands its firmware supports.

## Packets

[StripCommand.swift](../Shared/Strip/StripCommand.swift) encodes each standard command as nine bytes. All values in the packet column are hexadecimal.

| Command | Packet | Values |
| --- | --- | --- |
| Power on | `7e 00 04 01 00 00 00 00 ef` | |
| Power off | `7e 00 04 00 00 00 00 00 ef` | |
| Colour | `7e 00 05 03 RR GG BB 00 ef` | Red, green and blue, each 0–255 |
| Brightness | `7e 00 01 VV 00 00 00 00 ef` | 0–100, so 50% is `32` |
| Effect | `7e 00 03 EE 03 00 00 00 ef` | [Effect codes](../Shared/Strip/StripEffect.swift) from `87` to `9c` |
| Effect speed | `7e 00 02 VV 00 00 00 00 ef` | 0–100 |
| Set clock | `7e 00 83 HH MM SS WW 00 ef` | Hours, minutes, seconds and weekday, Monday = 1 |
| Hardware timer | `7e 00 82 HH MM 00 TT MK ef` | `TT` is `00` for on or `01` for off. Bits 0–6 of `MK` select Monday–Sunday and bit 7 enables the timer. |

Effect speed, clock and timer support vary by firmware. The clock and timer controls in Strip Lab are experimental. Lumi's regular [automations](../Shared/Automation) run on the phone or Mac independently of the controller's clock.

## Colour and timing

With default settings, selecting red sends `7e 00 05 03 ff 00 00 00 ef`. For saturated oranges and yellows, Lumi reduces green just before transmission. The Orange swatch keeps its saved RGB value of `255, 94, 0` and sends `255, 70, 0`. Yellow goes from `255, 204, 0` to `255, 160, 0`.

[Calibration](../Shared/Strip/Calibration.swift) applies white balance after that correction. The optional green/blue swap comes last. **Send raw bytes** bypasses all three steps and sends the bytes you enter unchanged.

[StripController](../Shared/Strip/StripController.swift) spaces writes at least 40 ms apart. While you drag a slider, the newest value replaces any pending value for that control. See the [packet tests](../LumiTests/StripTests.swift) for examples.

The effect codes are based on [arduino12/ble_rgb_led_strip_controller](https://github.com/arduino12/ble_rgb_led_strip_controller).
