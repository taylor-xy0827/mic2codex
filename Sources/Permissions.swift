import AppKit
import ApplicationServices

enum Permissions {
    static var inputGranted: Bool { CGPreflightListenEventAccess() }

    static func controlGranted(prompt: Bool = false) -> Bool {
        var options: [String: Any] = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt]
        if #available(macOS 27.3, *) {
            // kAXTrustedCheckOptionTargetBundleIdentifier is available in the
            // 27.3 SDK. Its documented CFString key also lets older SDKs build.
            options["AXTrustedCheckOptionTargetBundleIdentifier"] = "com.openai.codex"
        }
        return AXIsProcessTrustedWithOptions(options as CFDictionary)
    }

    static var ready: Bool { inputGranted && controlGranted() }

    static func openInputSettings() {
        _ = CGRequestListenEventAccess()
        openSettings("Privacy_ListenEvent")
    }

    static func openControlSettings() {
        _ = controlGranted(prompt: true)
        openSettings("Privacy_Accessibility")
    }

    private static func openSettings(_ pane: String) {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)") else { return }
        NSWorkspace.shared.open(url)
    }
}

final class PermissionSetup: NSObject, NSWindowDelegate {
    private let window: NSWindow
    private let inputStatus = NSTextField(labelWithString: "")
    private let controlStatus = NSTextField(labelWithString: "")
    private let instruction = NSTextField(wrappingLabelWithString: "")
    private let inputButton = NSButton(title: "Open Input Monitoring", target: nil, action: nil)
    private let controlButton = NSButton(title: "Allow Codex control", target: nil, action: nil)
    private var timer: Timer?
    private var requestedControl = false
    private let onReady: () -> Void

    init(onReady: @escaping () -> Void) {
        self.onReady = onReady
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 330),
                          styleMask: [.titled, .closable], backing: .buffered, defer: false)
        super.init()
        window.title = "Set up Mic2Codex"
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()

        let title = NSTextField(labelWithString: "Connect your microphone to Codex")
        title.font = .systemFont(ofSize: 21, weight: .semibold)
        let subtitle = NSTextField(wrappingLabelWithString: "Two macOS permissions are needed. Mic2Codex will check both and enable your DJI button as soon as you approve them.")
        subtitle.textColor = .secondaryLabelColor
        let inputTitle = NSTextField(labelWithString: "1. Input Monitoring")
        inputTitle.font = .systemFont(ofSize: 13, weight: .semibold)
        inputButton.target = self
        inputButton.action = #selector(requestInput)
        let controlTitle = NSTextField(labelWithString: "2. Codex app control")
        controlTitle.font = .systemFont(ofSize: 13, weight: .semibold)
        controlButton.target = self
        controlButton.action = #selector(requestControl)
        let restart = NSButton(title: "Restart Mic2Codex", target: self, action: #selector(restartApp))
        restart.bezelStyle = .rounded
        let later = NSButton(title: "Later", target: self, action: #selector(close))
        let actions = NSStackView(views: [restart, later])
        actions.orientation = .horizontal
        actions.spacing = 10

        instruction.textColor = .secondaryLabelColor
        instruction.font = .systemFont(ofSize: 11)
        let stack = NSStackView(views: [
            title, subtitle, inputTitle, inputStatus, inputButton,
            controlTitle, controlStatus, controlButton, instruction, actions
        ])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 7
        stack.translatesAutoresizingMaskIntoConstraints = false
        let content = NSView()
        content.addSubview(stack)
        window.contentView = content
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -24),
            stack.topAnchor.constraint(equalTo: content.topAnchor, constant: 22),
            subtitle.widthAnchor.constraint(equalTo: stack.widthAnchor),
            instruction.widthAnchor.constraint(equalTo: stack.widthAnchor)
        ])
        window.setContentSize(NSSize(width: 520, height: 360))
    }

    func show() {
        if Permissions.ready {
            onReady()
            return
        }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        requestedControl = false
        update()
        if !Permissions.inputGranted { _ = CGRequestListenEventAccess() }
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.update()
        }
    }

    private func update() {
        let input = Permissions.inputGranted
        let control = Permissions.controlGranted()
        inputStatus.stringValue = input ? "✓ Approved" : "Waiting for your approval in System Settings"
        controlStatus.stringValue = control ? "✓ Approved for ChatGPT / Codex" : "Waiting for your approval in System Settings"
        inputStatus.textColor = input ? .systemGreen : .secondaryLabelColor
        controlStatus.textColor = control ? .systemGreen : .secondaryLabelColor
        inputButton.isEnabled = !input
        controlButton.isEnabled = !control
        if #available(macOS 27.3, *) {
            instruction.stringValue = "Privacy & Security → System & App Protection Override → + → Mic2Codex → Choose Apps → ChatGPT. If Input Monitoring appears enabled but is blocked, remove and re-add Mic2Codex, then restart."
        } else {
            instruction.stringValue = "Open Privacy & Security to enable both permissions for Mic2Codex. If macOS requests a restart, use Restart Mic2Codex."
        }
        if input && control {
            timer?.invalidate()
            timer = nil
            window.close()
            onReady()
        } else if input && !requestedControl {
            requestedControl = true
            _ = Permissions.controlGranted(prompt: true)
        }
    }

    @objc private func requestInput() {
        Permissions.openInputSettings()
    }

    @objc private func requestControl() {
        requestedControl = true
        Permissions.openControlSettings()
    }

    @objc private func restartApp() {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        process.arguments = ["-n", Bundle.main.bundlePath]
        do {
            try process.run()
            NSApp.terminate(nil)
        } catch {
            instruction.stringValue = "Quit Mic2Codex and open it again to refresh permissions."
        }
    }

    @objc private func close() { window.close() }

    func windowWillClose(_ notification: Notification) {
        timer?.invalidate()
        timer = nil
    }
}
