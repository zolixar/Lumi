<p align="center">
  <img src="docs/images/icon.png" width="84" height="84" alt="" />
</p>
<h1 align="center">Lumi</h1>
<p align="center">
  Control an ELK-BLEDOM Bluetooth LED strip from your iPhone or Mac.<br />
  <a href="https://www.ameurelheni.com/Lumi/#remote"><strong>Try the interactive demo</strong></a> ·
  <a href="#getting-started">Build from source</a> ·
  <a href="docs/bluetooth.md">Bluetooth protocol</a>
</p>

Drag a finger up or down the wall in Lumi to adjust the brightness, double-tap to toggle the lights, or ask Siri to “Set Lumi to 50 percent.” Put a strip behind your monitor and **Movie mode** can match the glow to the colours at the edges of the screen.

Lumi runs locally. The iPhone and Mac apps can each control the strip on their own over Bluetooth. Pair them over Wi-Fi to sync modes and schedules, control Movie mode from the sofa, or reach the strip through your Mac. No account or cloud service is required.

<p align="center">
  <img src="docs/images/home.png" width="31%" alt="Home with the Sunset mode at 70% brightness" />
  <img src="docs/images/modes.png" width="31%" alt="Saved modes including Reading, Relax and Movie mode" />
  <img src="docs/images/effects.png" width="31%" alt="Living Light scenes with brightness and speed controls" />
</p>

- **Save a mode.** Pick a colour, tune the warmth of white light, or choose from six animated scenes and 22 built-in strip effects. Save the brightness and speed with the mode.
- **Set a routine.** Fade in before sunrise, turn on a reading light at sunset, or start a sleep timer. Follow the Sun adjusts warmth and brightness over the day.
- **Use a shortcut.** Control the lights from Siri, Shortcuts, widgets or Control Centre. A Live Activity shows active scenes, sleep timers and Movie mode.
- **Match your Mac.** Sample the whole display or favour the edges, adjust how quickly the light follows a scene change, and optionally let system audio drive the brightness.

<details>
  <summary>See automations and strip settings</summary>
  <p align="center">
    <img src="docs/images/automations.png" width="34%" alt="Sunrise and sunset schedules with gradual fades" />
    <img src="docs/images/settings.png" width="34%" alt="Strip connection, white balance and Mac pairing settings" />
  </p>
</details>

## Compatibility

Look for a Bluetooth Low Energy controller whose name starts with **`ELK-BLEDOM`**. Lumi expects service `FFF0` and writable characteristic `FFF3`. The controller matters more than the type of LED tape. The whole strip displays one colour at a time.

Most of these controllers accept one connection at a time. If Lumi can't find yours, close other lighting apps and Bluetooth scanners, then open **Settings → Switch or find strips**. If green and blue are reversed, enable **Swap green and blue**.

## Getting started

Open [Lumi.xcodeproj](Lumi.xcodeproj) in Xcode 27 or later. Both apps use SwiftUI and Apple frameworks, with no external packages to install.

| Scheme | Destination | First run |
| --- | --- | --- |
| `Lumi` | iPhone or simulator, iOS 27+ | Try a colour on the Home screen, then save it under Modes. |
| `LumiMac` | Mac, macOS 15+ | Click the strip icon in the menu bar. Allow Bluetooth access to control a strip. |

### Try it without hardware

Run **Lumi** on an iPhone simulator. It simulates a connected strip, so you can change colours and inspect the bytes in **Settings → Strip Lab & packet log**. To see the disconnected state, add `-noStrip` under **Run → Arguments** in the scheme editor.

### Install on an iPhone

1. Create `Config/Local.xcconfig` with your Apple team ID and a unique base bundle identifier. Git ignores this file.

   ```xcconfig
   DEVELOPMENT_TEAM = YOUR_TEAM_ID
   LUMI_BUNDLE_ID = com.yourdomain.lumi
   ```

2. Register the matching App Group (for this example, `group.com.yourdomain.lumi`) for both **Lumi** and **LumiWidgets**. Check **Signing & Capabilities** for both targets. The [shared configuration](Config/Lumi.xcconfig) supplies the base ID for the app, extensions and tests.
3. Select your iPhone, run **Lumi**, and allow Bluetooth access. Turn the strip on and try “Lumi red.”

### Connect a Mac

Run **LumiMac** on the same local network. On iPhone, tap **Settings → Connect your Mac** and click **Allow** on the Mac. For Movie mode, grant **Screen & System Audio Recording** access and reopen Lumi. Some video services block capture, which can leave the lights dark.

The iPhone runs schedules while Lumi is open. For unattended schedules, keep Lumi running on an awake Mac within Bluetooth range. You can also use a time-of-day automation in Shortcuts with **Run Lumi Automations**.

## Privacy

- Movie mode processes screen pixels and optional audio on the Mac. It sends the resulting colour to the strip and can show a colour preview on iPhone. Lumi never saves or transmits the frames or audio.
- The iPhone signs requests with a key stored in Keychain. The Mac asks before accepting a new phone. The local connection uses plain TCP, so use a trusted network. Synced settings can include the coordinates used for sunrise and sunset.
- Pick a city to calculate solar times without granting location access. **Keep JSON backups private.** They can include coordinates, schedules and saved modes.

## Development

The [iPhone app](Lumi) routes actions from [Siri](Lumi/Siri) and [widgets](LumiWidgets) to Bluetooth or the [Mac app](LumiMac). The app and widgets exchange [snapshots](LumiWidgetShared/Snapshot.swift) through the App Group. Both apps share the [strip controller](Shared/Strip), [scheduling engine](Shared/Automation) and [local network protocol](Shared/Remote).

Run the test suites from the repository root. Substitute an installed iOS 27 simulator name if needed.

```sh
xcodebuild test -project Lumi.xcodeproj -scheme LumiMac -destination 'platform=macOS'
xcodebuild test -project Lumi.xcodeproj -scheme Lumi -destination 'platform=iOS Simulator,name=iPhone 18 Pro'
```

For a compatibility report, include the controller model, OS version, steps to reproduce and the relevant [packet bytes](docs/bluetooth.md). Remove personal details and device identifiers before posting.

## License

[MIT](LICENSE) © 2026 [Ameur El Heni](https://www.ameurelheni.com/)
