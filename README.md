# Mic2Codex

<img src="Assets/AppIcon.png" width="120" alt="Mic2Codex app icon">

Use the button on your DJI Mic Mini 2 to start, stop, and send Codex voice dictation from your Mac.

## Download & install

**[Download Mic2Codex v0.1.2 for Apple silicon (.dmg)](https://github.com/taylor-xy0827/mic2codex/releases/download/v0.1.2/Mic2Codex-0.1.2-arm64.dmg)** · [All releases](https://github.com/taylor-xy0827/mic2codex/releases)

Requires macOS 14 or later, the ChatGPT/Codex desktop app, and a DJI Mic Mini 2 with its USB-C receiver.

1. Open the DMG and drag **Mic2Codex** into **Applications**.
2. Connect your DJI receiver and turn on the transmitter (solid green status light).
3. Open Mic2Codex and complete the first-run permission setup for Input Monitoring and ChatGPT/Codex app control. Approve any macOS prompts and restart the app if requested.

Mic2Codex will automatically enable button mapping after permissions are approved.

> This is an ad-hoc-signed pre-release build. On a new Mac, macOS may require approval in Privacy & Security before opening it. Apple notarization is pending.

## Use

Choose a Codex conversation and select your preferred **Send mode** from the Mic2Codex menu bar.

| Click | Manual send | Auto-send |
| --- | --- | --- |
| First | Start dictation | Start dictation |
| Second | Stop and transcribe | Stop, transcribe, and send |
| Third | Send | Start next dictation |

Mic2Codex brings Codex to the foreground when needed. It automatically uses the default app-scoped dictation shortcut (Command+Shift+D) or a compatible custom binding. If necessary, you can change the shortcut from the menu.

Space physical clicks apart. Rapid double-clicking the DJI linking button can switch the transmitter to Bluetooth mode, and a long hold starts pairing. If the light flashes blue, double-click the linking button to return to receiver mode.

## Open at login

On your Mac, go to **System Settings → General → Login Items & Extensions → Open at Login**, click **+**, and select Mic2Codex.

## Project

- [Releases](https://github.com/taylor-xy0827/mic2codex/releases)
- [Automated builds](https://github.com/taylor-xy0827/mic2codex/actions/workflows/package.yml)
- [Design and research](docs/design.md)

MIT license.
