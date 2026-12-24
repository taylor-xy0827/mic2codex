# Mic2Codex

<img src="Assets/AppIcon.png" width="120" alt="Mic2Codex app icon">

Use the button on your DJI Mic Mini 2 to start, stop, and send Codex voice dictation from your Mac.

## Download & install

**[Download Mic2Codex v0.1.3 for Apple silicon (.dmg)](https://github.com/taylor-xy0827/mic2codex/releases/download/v0.1.3/Mic2Codex-0.1.3-arm64.dmg)** · [All releases](https://github.com/taylor-xy0827/mic2codex/releases)

Requires macOS 14 or later, the ChatGPT/Codex desktop app, and a DJI Mic Mini 2 with its USB-C receiver.

1. Open the DMG and drag **Mic2Codex** into **Applications**.
2. Connect your DJI receiver and turn on the transmitter (solid green status light).
3. Open Mic2Codex and complete the first-run permission setup for Input Monitoring and ChatGPT/Codex app control. Approve any macOS prompts and restart the app if requested.

Mic2Codex will automatically enable button mapping after permissions are approved.

**Upgrading from an older build?** Quit Mic2Codex before replacing it. If macOS still asks for Input Monitoring after the upgrade, remove the old Mic2Codex entry in System Settings → Privacy & Security → Input Monitoring, add the copy in Applications, then reopen it.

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

## What's new in 0.1.3

After a desktop app restart, macOS could expose the Codex window without its message field. On the first click, Mic2Codex now reads the app's accessibility role (`AXRole`) and waits up to two seconds for the field to become readable before starting dictation.

If you hear a beep and recording doesn't start, open a Codex conversation and try again. In Auto-send mode, the second click stops dictation. Mic2Codex checks that the transcript is in the same conversation window and restores focus before pressing Return.

See the [investigation and restart checks](docs/design.md#013-排查记录重启后找不到输入框) for details.

## Build from source

On macOS with Xcode Command Line Tools installed, run `./build.sh` for `build/Mic2Codex.app` or `./package.sh` for a signed app and verified DMG in `build/`.

## Open at login

On your Mac, go to **System Settings → General → Login Items & Extensions → Open at Login**, click **+**, and select Mic2Codex.

## Project

- [Releases](https://github.com/taylor-xy0827/mic2codex/releases)
- [Automated builds](https://github.com/taylor-xy0827/mic2codex/actions/workflows/package.yml)
- [Design and troubleshooting](docs/design.md)
- [Initial hardware research](docs/research.md)

MIT license.
