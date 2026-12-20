# Mic2Codex

<img src="Assets/AppIcon.png" width="120" alt="Mic2Codex app icon">

A small native macOS menu bar utility that maps the DJI Mic Mini 2 transmitter button to Codex dictation.

**Status:** local prototype. Build, receiver connection, physical button events, Codex in-app dictation start/stop, and recovery after an empty transcript have been verified on macOS 27.3. Nonempty transcription into Codex and manual third-click submission have also been confirmed end-to-end. The local prototype passed repeated manual three-click submissions and automatic two-click submission, including the asynchronous composer refocus retry. The v0.1.1 GitHub Actions DMG was also downloaded, installed after resetting the app’s own permissions and settings, and successfully used for first-run approval and a three-click submission on macOS 27.3.

## Download

Download the Apple silicon DMG from [GitHub Releases](https://github.com/taylor-xy0827/mic2codex/releases). Open the disk image and drag Mic2Codex into Applications.

The current preview is locally/ad-hoc signed and has not been Apple-notarized. On a new Mac, Gatekeeper may ask you to approve opening it through Privacy & Security. Open it only if you trust the source.

## Setup

1. Connect the DJI USB-C receiver and pair the transmitter.
2. Open Mic2Codex. The first-run **Permission setup** window requests Input Monitoring and Codex app control and shows both authorization states. If macOS sends you to System Settings, approve the requested permissions there. On macOS 27.3, use Privacy & Security → System & App Protection Override → + → Mic2Codex → Choose Apps → ChatGPT.
3. If macOS requests a restart, use the system's Quit & Reopen option or the setup window's Restart Mic2Codex button. Mapping enables automatically once both permissions are approved.
4. In ChatGPT/Codex Settings → Keyboard Shortcuts, check the app-scoped **Dictation** command (default Command+Shift+D). A compatible custom binding is read from the local Codex keybindings file.
5. Choose a Codex conversation. Under **Send mode** in the menu bar choose **Manual send — 3 clicks** or **Auto-send — 2 clicks**. The selected mode has a checkmark. Change modes while the app is Ready.

The OS requires the user to approve permissions; the app checks and guides the process in one setup window.

## Workflow

| Click | Manual mode | Auto-send mode |
| --- | --- | --- |
| First | Start dictation | Start dictation |
| Second | Stop dictation | Stop, then send once text is detected |
| Third | Send detected text | Start another dictation |

The app activates Codex even when another app is frontmost. It sends the app-scoped Dictation shortcut directly to the Codex process and checks the focused accessibility element before sending. A third click during transcription queues the send. Empty dictation resets to Ready; the app optionally checks local Codex dictation completion metadata without logging transcript text. If the composer changes or cannot be read, sending is blocked and the user can review the prompt and submit manually. Reset/cancel session clears the mapping state.

The receiver is matched by its USB vendor/product and consumer-control usage; microphone audio remains available for Codex. Bluetooth-only mode is outside the MVP. Physical long holds are reserved for device pairing. Rapid double-clicking the DJI linking button can switch the transmitter to Bluetooth mode; space clicks apart. If the transmitter flashes blue, double-click its linking button to return to receiver mode, or re-pair it with the receiver. A solid green status LED indicates the receiver link.

## Build and package

```sh
./build.sh
open build/Mic2Codex.app
./package.sh
```

GitHub Actions → Build macOS DMG → Run workflow builds the Apple silicon DMG on a hosted macOS runner and publishes it as a downloadable artifact. Provide an existing release tag to attach the DMG to that release. Pushing a version tag such as `v0.1.1` also starts the packaging and release workflow.

The app and menu-bar icons are generated locally from the original artwork in `Assets/GenerateIcons.swift`. The local build is ad-hoc signed. macOS may retain an invalid Input Monitoring entry after each rebuild; remove the Mic2Codex entry and add the current app bundle again. See [research](docs/research.md) and [design](docs/design.md).

MIT license.
