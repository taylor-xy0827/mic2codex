# Mic2Codex

<img src="Assets/AppIcon.png" width="120" alt="Mic2Codex app icon">

A small native macOS menu bar utility that maps the DJI Mic Mini 2 transmitter button to Codex dictation.

**Status:** local prototype. Build, receiver connection, physical button events, Codex in-app dictation start/stop, and recovery after an empty transcript have been verified on macOS 27.3. Nonempty transcription into Codex and manual third-click submission have also been confirmed end-to-end. The latest build passed a further manual three-click submission. Automatic sending and the particular refocus-retry branch still require physical verification.

## Setup

1. Connect the DJI USB-C receiver and pair the transmitter.
2. In ChatGPT/Codex Settings → Keyboard Shortcuts, check the app-scoped **Dictation** command (the current app defaults to Command+Shift+D). Mic2Codex can read a compatible custom binding from the local Codex keybindings file.
3. Build with Xcode Command Line Tools using `./build.sh`, then open `build/Mic2Codex.app`.
4. In the Mic2Codex menu, choose Grant permissions and enable Input Monitoring and app control for Mic2Codex. On macOS 27.3, grant access in Privacy & Security → System & App Protection Override → Choose Apps → ChatGPT only. On older macOS versions use Accessibility. Restart if macOS requests it.
5. Choose Enable mapping; select the current Codex conversation and focus its composer.

## Workflow

| Click | Manual mode | Auto-send mode |
| --- | --- | --- |
| First | Start dictation | Start dictation |
| Second | Stop dictation | Stop, then send once text is detected |
| Third | Send detected text | Start another dictation |

The app activates Codex even when another app is frontmost. It sends the app-scoped Dictation shortcut directly to the Codex process and checks the focused accessibility element before sending. A third click during transcription queues the send. Empty dictation resets to Ready; the app optionally checks local Codex dictation completion metadata without logging transcript text. If the composer changes or cannot be read, sending is blocked and the user can review the prompt and submit manually. Reset/cancel session clears the mapping state.

The receiver is matched by its USB vendor/product and consumer-control usage; microphone audio remains available for Codex. Bluetooth-only mode is outside the MVP. Physical long holds are reserved for device pairing. Rapid double-clicking the DJI linking button can switch the transmitter to Bluetooth mode; space clicks apart. If the transmitter flashes blue, double-click its linking button to return to receiver mode, or re-pair it with the receiver. A solid green status LED indicates the receiver link.

## Build

```sh
./build.sh
open build/Mic2Codex.app
```

The app and menu-bar icons are generated locally from the original artwork in `Assets/GenerateIcons.swift`. The local build is ad-hoc signed. macOS may retain an invalid Input Monitoring entry after each rebuild; remove the Mic2Codex entry and add the current app bundle again. See [research](docs/research.md) and [design](docs/design.md).

MIT license.
