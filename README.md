# Orbit Dial

A macOS menu bar app for the Microsoft Surface Dial. Turn to scroll or switch conversations, hold to dictate with Handy, and tap to open a radial menu at the pointer. Each app remembers its own rotation setting.

<p align="center">
  <img src="Wheel.png" width="340" alt="Orbit Dial action wheel">
  <img src="Options.png" width="340" alt="Claude rotation settings with Sessions selected">
</p>

## Install

1. Download the universal ZIP from [Releases](https://github.com/B-1P/orbit-dial/releases/latest). Orbit targets macOS 14 or later on Intel and Apple silicon.
2. Unzip and move Orbit Dial.app to Applications. The release is locally signed and **not notarized by Apple**. macOS may block opening it. Review the source and build locally if you prefer.
3. Pair your Surface Dial in Bluetooth settings. Open Orbit Dial and look for the gauge in the menu bar.
4. Allow Orbit Dial in System Settings → Privacy & Security → Accessibility for scrolling and shortcuts. If the report count stays at zero while connected, check Input Monitoring and restart Orbit.

## Controls

| Gesture | Action |
| --- | --- |
| Turn | Scroll by default. Switch sessions in the ChatGPT and Claude desktop apps. |
| Tap | Open the wheel, then turn to highlight and press to choose. |
| Hold while closed | Dictate with [Handy](https://github.com/cjpais/Handy). Release to finish. |
| Double tap while closed | Send Return. This can submit the current message. |
| Hold while open | Dismiss the wheel or leave navigation. |

Choose **Options** in the wheel to save a rotation action for the frontmost app. All sites in a browser share its setting. Choices include scroll, pan, tabs, cursor, up/down, and zoom. Sessions appears for supported assistants. Change the fallback or reset an app from the menu bar.

**Clear text** selects and deletes the entire focused text field. It can remove text entered before dictation. **Control + Option + D** opens the wheel without a Dial. See the [quick guide](Guide.txt) for more controls.

## Compatibility and privacy

- Dictation uses Handy at `/Applications/Handy.app`. Start with Handy idle. Orbit toggles transcription on press-and-hold and again on release. Handy handles recording, transcription and pasting.
- Session shortcuts target the desktop apps with bundle IDs `com.openai.codex` and `com.anthropic.claudefordesktop`. Shortcuts may vary by version and keyboard layout.
- Orbit listens for the Dial’s HID reports and posts local input events. It uses Accessibility to check field roles before clearing text. It does not upload transcripts or read text field contents.
- This is an independent project unaffiliated with Microsoft, OpenAI, Anthropic or Handy.

## Build and test

With Xcode installed, run the following in a fresh checkout for a local ad hoc build. See [Signing](SIGNING.md) for stable signing across updates.

```sh
ORBIT_SIGN_IDENTITY=- ./build.sh
swiftc -module-cache-path .cache Sources/Dial.swift Sources/Rotation.swift Tests/main.swift -o .cache/test
.cache/test
"./Orbit Dial.app/Contents/MacOS/OrbitDial" --preview "$PWD/Wheel.png"
```

The preview exercises simulated button and rotation gestures without recording or submitting text.

## References

The [Surface Dial HID report notes](https://github.com/specis/apple-surface-dial#how-it-works) and [Handy CLI documentation](https://github.com/cjpais/Handy#readme) informed the device and transcription integrations.
