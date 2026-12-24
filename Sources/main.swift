import AppKit
import ApplicationServices
import IOKit.hid
import OSLog

private let logger = Logger(subsystem: "io.github.mic2codex", category: "diagnostics")

private let codexID = "com.openai.codex"
private let vendorID = 0x2CA3
private let productID = 0x4011

final class Receiver {
    private var manager: IOHIDManager?
    private var devices = Set<IOHIDDevice>()
    private var pressed = Set<UInt32>()
    private var lastTap = Date.distantPast
    var onTap: (() -> Void)?
    var onConnection: ((Bool) -> Void)?

    func start() {
        guard manager == nil else { return }
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, 0)
        self.manager = manager
        IOHIDManagerSetDeviceMatching(manager, [
            kIOHIDVendorIDKey: vendorID,
            kIOHIDProductIDKey: productID,
            kIOHIDPrimaryUsagePageKey: 0x0C,
            kIOHIDPrimaryUsageKey: 1
        ] as CFDictionary)
        let context = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterDeviceMatchingCallback(manager, { context, _, _, device in
            guard let context else { return }
            Unmanaged<Receiver>.fromOpaque(context).takeUnretainedValue().connect(device)
        }, context)
        IOHIDManagerRegisterDeviceRemovalCallback(manager, { context, _, _, device in
            guard let context else { return }
            Unmanaged<Receiver>.fromOpaque(context).takeUnretainedValue().disconnect(device)
        }, context)
        IOHIDManagerRegisterInputValueCallback(manager, { context, _, _, value in
            guard let context else { return }
            Unmanaged<Receiver>.fromOpaque(context).takeUnretainedValue().handle(value)
        }, Unmanaged.passUnretained(self).toOpaque())
        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        let result = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeSeizeDevice))
        logger.notice("HID manager open result: \(result)")
        if result != kIOReturnSuccess {
            onConnection?(false)
        }
    }

    private func connect(_ device: IOHIDDevice) {
        devices.insert(device)
        logger.notice("DJI receiver connected")
        onConnection?(true)
    }

    private func disconnect(_ device: IOHIDDevice) {
        devices.remove(device)
        logger.notice("DJI receiver disconnected")
        pressed.removeAll()
        onConnection?(!devices.isEmpty)
    }

    private func handle(_ value: IOHIDValue) {
        let element = IOHIDValueGetElement(value)
        guard IOHIDElementGetUsagePage(element) == 0x0C else { return }
        let usage = IOHIDElementGetUsage(element)
        guard usage == 0xE9 || usage == 0xEA else { return }
        let down = IOHIDValueGetIntegerValue(value) != 0
        logger.notice("DJI button usage=\(usage) down=\(down)")
        if down {
            guard pressed.insert(usage).inserted else { return }
            guard Date().timeIntervalSince(lastTap) >= 0.18 else { return }
            lastTap = Date()
            onTap?()
        } else {
            pressed.remove(usage)
        }
    }

    func stop() {
        guard let manager else { return }
        for device in Array(devices) { disconnect(device) }
        IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        IOHIDManagerClose(manager, 0)
        self.manager = nil
    }
}

struct Shortcut {
    let key: CGKeyCode
    let flags: CGEventFlags

    static func parse(_ raw: String) -> Shortcut? {
        let words = raw.lowercased().split(separator: "+").map { $0.trimmingCharacters(in: .whitespaces) }
        let codes: [String: CGKeyCode] = ["a":0,"s":1,"d":2,"f":3,"h":4,"g":5,"z":6,"x":7,"c":8,"v":9,"b":11,"q":12,"w":13,"e":14,"r":15,"y":16,"t":17,"o":31,"u":32,"i":34,"p":35,"l":37,"j":38,"k":40,"n":45,"m":46,"space":49,"f13":105,"f14":107,"f15":113,"f16":106,"f17":64,"f18":79,"f19":80]
        guard let last = words.last, let key = codes[last] else { return nil }
        var flags = CGEventFlags()
        for word in words.dropLast() {
            switch word {
            case "ctrl", "control": flags.insert(.maskControl)
            case "shift": flags.insert(.maskShift)
            case "cmd", "command": flags.insert(.maskCommand)
            case "opt", "option", "alt": flags.insert(.maskAlternate)
            default: return nil
            }
        }
        return Shortcut(key: key, flags: flags)
    }

    func tap(pid: pid_t) {
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: down)
            event?.flags = flags
            event?.postToPid(pid)
        }
    }
}

final class App: NSObject, NSApplicationDelegate {
    enum Phase: String { case idle = "Ready", activating = "Opening Codex", recording = "Listening", transcribing = "Transcribing", pending = "Ready to send", sending = "Sending" }
    private let receiver = Receiver()
    private lazy var permissionSetup = PermissionSetup { [weak self] in
        self?.enableMapping()
    }
    private let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let stateItem = NSMenuItem()
    private let connectionItem = NSMenuItem()
    private let manualModeItem = NSMenuItem(title: "Manual send — 3 clicks", action: nil, keyEquivalent: "")
    private let autoModeItem = NSMenuItem(title: "Auto-send — 2 clicks", action: nil, keyEquivalent: "")
    private let shortcutItem = NSMenuItem()
    private let enabledItem = NSMenuItem()
    private let diagnosticItem = NSMenuItem()
    private var phase = Phase.idle { didSet {
        logger.notice("Phase: \(self.phase.rawValue, privacy: .public)")
        refresh()
    } }
    private var diagnosticOnly = false
    private var connected = false { didSet { refresh() } }
    private var enabled = false { didSet { refresh() } }
    private var autoSend = UserDefaults.standard.bool(forKey: "autoSend")
    private var shortcutText = UserDefaults.standard.string(forKey: "composerShortcut") ?? App.configuredCodexShortcut() ?? "cmd+shift+d"

    private static func configuredCodexShortcut() -> String? {
        let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex/keybindings.json")
        guard let data = try? Data(contentsOf: url),
              let entries = try? JSONDecoder().decode([[String: String]].self, from: data),
              let value = entries.first(where: { $0["command"] == "composer.toggleDictation" })?["key"],
              Shortcut.parse(value) != nil else { return nil }
        return value
    }
    private var target: NSRunningApplication?
    private var originalWindow: AXUIElement?
    private var originalText: String?
    private var originalComposer: AXUIElement?
    private var work: DispatchWorkItem?
    private var recordingStartedAt: Date?
    private var sendRequested = false
    private var transcriptReady = false
    private var completedTranscript: String?
    private var stopTime: Date?
    private var deadline: Date?

    // This optional local metadata is used only to identify completed/empty
    // composer dictation. No transcript is logged or saved by Mic2Codex.
    private struct DictationResult: Decodable {
        let createdAtMs: Double
        let surface: String?
        let status: String
        let text: String?
    }

    private func completedDictation() -> DictationResult? {
        guard let recordingStartedAt else { return nil }
        let directory = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex/dictation-history")
        guard let entries = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles]) else { return nil }
        let results = entries.compactMap { entry -> DictationResult? in
            guard let modified = try? entry.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate,
                  modified >= recordingStartedAt,
                  let data = try? Data(contentsOf: entry.appendingPathComponent("metadata.json")),
                  let metadata = try? JSONDecoder().decode(DictationResult.self, from: data),
                  metadata.surface == "composer",
                  Date(timeIntervalSince1970: metadata.createdAtMs / 1000) >= recordingStartedAt,
                  metadata.status == "completed" else { return nil }
            return metadata
        }
        return results.min(by: { $0.createdAtMs < $1.createdAtMs })
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        let menu = NSMenu()
        menu.autoenablesItems = false
        stateItem.isEnabled = false
        connectionItem.isEnabled = false
        menu.addItem(stateItem)
        menu.addItem(connectionItem)
        menu.addItem(.separator())
        add(enabledItem, action: #selector(toggleEnabled), to: menu)
        add(diagnosticItem, action: #selector(toggleDiagnostic), to: menu)
        menu.addItem(.separator())
        let modeHeading = NSMenuItem(title: "Send mode", action: nil, keyEquivalent: "")
        modeHeading.isEnabled = false
        menu.addItem(modeHeading)
        add(manualModeItem, action: #selector(selectManualMode), to: menu)
        add(autoModeItem, action: #selector(selectAutoMode), to: menu)
        menu.addItem(.separator())
        add(shortcutItem, action: #selector(configureShortcut), to: menu)
        add(NSMenuItem(title: "Reset / cancel session", action: nil, keyEquivalent: ""), action: #selector(reset), to: menu)
        add(NSMenuItem(title: "Permission setup…", action: nil, keyEquivalent: ""), action: #selector(permissions), to: menu)
        menu.addItem(.separator())
        add(NSMenuItem(title: "Quit Mic2Codex", action: nil, keyEquivalent: "q"), action: #selector(quit), to: menu)
        status.menu = menu
        receiver.onTap = { [weak self] in self?.tap() }
        receiver.onConnection = { [weak self] value in
            self?.connected = value
            if !value { self?.reset() }
        }
        refresh()
        if UserDefaults.standard.object(forKey: "mappingEnabled") as? Bool != false {
            if Permissions.ready {
                enableMapping()
            } else {
                permissionSetup.show()
            }
        }
    }

    private func add(_ item: NSMenuItem, action: Selector, to menu: NSMenu) {
        item.target = self
        item.action = action
        menu.addItem(item)
    }

    private func refresh() {
        let iconName = phase == .recording ? "MenuIconRecording" : "MenuIcon"
        if let url = Bundle.main.url(forResource: iconName, withExtension: "png"),
           let icon = NSImage(contentsOf: url) {
            icon.size = NSSize(width: 22, height: 18)
            icon.isTemplate = true
            icon.accessibilityDescription = "Mic2Codex"
            status.button?.image = icon
        } else {
            status.button?.image = NSImage(systemSymbolName: "mic", accessibilityDescription: "Mic2Codex")
        }
        status.button?.title = phase == .idle ? "" : " " + phase.rawValue
        stateItem.title = "Mic2Codex • " + phase.rawValue
        connectionItem.title = connected ? "DJI receiver ready" : "DJI receiver unavailable"
        diagnosticItem.title = diagnosticOnly ? "✓ Button test only" : "Button test only"
        enabledItem.title = enabled ? "Disable mapping" : "Enable mapping"
        manualModeItem.state = autoSend ? .off : .on
        autoModeItem.state = autoSend ? .on : .off
        manualModeItem.isEnabled = phase == .idle
        autoModeItem.isEnabled = phase == .idle
        shortcutItem.title = "Dictation shortcut: " + shortcutText
    }

    @objc private func permissions() {
        UserDefaults.standard.set(true, forKey: "mappingEnabled")
        permissionSetup.show()
    }

    private func enableMapping() {
        guard !enabled, Permissions.inputGranted, diagnosticOnly || Permissions.controlGranted() else { return }
        enabled = true
        UserDefaults.standard.set(true, forKey: "mappingEnabled")
        receiver.start()
        logger.notice("Enabled mapping with approved permissions")
    }

    @objc private func toggleEnabled() {
        if enabled {
            reset()
            receiver.stop()
            enabled = false
            UserDefaults.standard.set(false, forKey: "mappingEnabled")
        } else if Permissions.inputGranted && (diagnosticOnly || Permissions.controlGranted()) {
            enableMapping()
        } else {
            permissions()
        }
    }

    @objc private func toggleDiagnostic() {
        reset()
        diagnosticOnly.toggle()
        refresh()
        logger.notice("Button test mode: \(self.diagnosticOnly)")
    }

    @objc private func selectManualMode() { setSendMode(automatic: false) }

    @objc private func selectAutoMode() { setSendMode(automatic: true) }

    private func setSendMode(automatic: Bool) {
        guard phase == .idle else { return }
        autoSend = automatic
        UserDefaults.standard.set(autoSend, forKey: "autoSend")
        refresh()
    }

    @objc private func configureShortcut() {
        guard phase == .idle else { return }
        let alert = NSAlert()
        alert.messageText = "Codex in-app dictation shortcut"
        alert.informativeText = "Use the Dictation command in Codex Settings → Keyboard Shortcuts. Example: cmd+shift+d."
        let field = NSTextField(string: shortcutText)
        field.frame.size.width = 240
        alert.accessoryView = field
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn, Shortcut.parse(field.stringValue) != nil else { return }
        shortcutText = field.stringValue
        UserDefaults.standard.set(shortcutText, forKey: "composerShortcut")
        refresh()
    }

    private func axValue(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
        var result: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, attribute as CFString, &result) == .success ? result : nil
    }

    private func axElement(_ element: AXUIElement, _ attribute: String) -> AXUIElement? {
        guard let result = axValue(element, attribute), CFGetTypeID(result) == AXUIElementGetTypeID() else { return nil }
        return (result as! AXUIElement)
    }

    private func axApp(_ app: NSRunningApplication) -> AXUIElement {
        AXUIElementCreateApplication(app.processIdentifier)
    }

    private func focusedComposer(_ app: NSRunningApplication) -> AXUIElement? {
        guard let element = axElement(axApp(app), kAXFocusedUIElementAttribute) else {
            logger.debug("Codex focused element unavailable")
            return nil
        }
        guard let role = axValue(element, kAXRoleAttribute) as? String else { return nil }
        logger.debug("Codex focused role: \(role, privacy: .public)")
        guard role == kAXTextAreaRole || role == kAXTextFieldRole else { return nil }
        return element
    }

    private func focusedText(_ app: NSRunningApplication) -> String? {
        guard let element = focusedComposer(app) else { return nil }
        return axValue(element, kAXValueAttribute) as? String
    }

    private func sameWindow(_ app: NSRunningApplication) -> Bool {
        guard let originalWindow, let current = axElement(axApp(app), kAXFocusedWindowAttribute) else { return false }
        return CFEqual(originalWindow, current)
    }

    private func tap() {
        guard enabled, let shortcut = Shortcut.parse(shortcutText) else { return }
        if diagnosticOnly {
            logger.notice("Test button click received")
            NSSound.beep()
            return
        }
        switch phase {
        case .idle:
            guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: codexID).first else {
                NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications/ChatGPT.app"))
                return
            }
            target = app
            phase = .activating
            if NSWorkspace.shared.frontmostApplication?.processIdentifier != app.processIdentifier {
                app.activate(options: [])
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                guard let self, self.phase == .activating, NSWorkspace.shared.frontmostApplication?.processIdentifier == app.processIdentifier else {
                    self?.reset()
                    return
                }
                // Electron can expose the web content on demand after an AXRole query.
                let root = self.axApp(app)
                let role = self.axValue(root, kAXRoleAttribute) as? String
                logger.notice("Codex application AXRole: \(role ?? "unavailable", privacy: .public)")
                self.originalWindow = self.axElement(root, kAXFocusedWindowAttribute)
                self.waitForComposer(app, shortcut: shortcut, until: .now() + 2)
            }
        case .recording:
            guard let target else { reset(); return }
            shortcut.tap(pid: target.processIdentifier)
            logger.notice("Posted app-scoped stop dictation shortcut to Codex")
            phase = .transcribing
            sendRequested = autoSend
            stopTime = Date()
            deadline = Date().addingTimeInterval(15)
            waitForText()
        case .pending:
            if transcriptReady {
                send()
            } else {
                sendRequested = true
                phase = .transcribing
                waitForText()
            }
        case .transcribing:
            sendRequested = true
            waitForText()
        case .activating, .sending:
            break
        }
    }

    private func waitForComposer(_ app: NSRunningApplication, shortcut: Shortcut, until limit: DispatchTime) {
        guard phase == .activating, target?.processIdentifier == app.processIdentifier else { return }
        guard !app.isTerminated, sameWindow(app),
              NSWorkspace.shared.frontmostApplication?.processIdentifier == app.processIdentifier else {
            reset()
            return
        }
        guard let composer = findComposer(app), let text = textValue(composer) else {
            guard DispatchTime.now() < limit else {
                logger.notice("Codex composer unavailable after AXRole query; cancelled before dictation")
                reset()
                NSSound.beep()
                return
            }
            let item = DispatchWorkItem { [weak self] in
                self?.waitForComposer(app, shortcut: shortcut, until: limit)
            }
            work = item
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1, execute: item)
            return
        }
        originalComposer = composer
        originalText = text
        logger.notice("Codex composer readable: true")
        recordingStartedAt = Date()
        shortcut.tap(pid: app.processIdentifier)
        logger.notice("Posted app-scoped dictation shortcut to Codex")
        phase = .recording
    }

    private func textValue(_ element: AXUIElement) -> String? {
        let value = axValue(element, kAXValueAttribute)
        if let text = value as? String { return text }
        return (value as? NSAttributedString)?.string
    }

    private func normalized(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private func findComposer(_ app: NSRunningApplication, matching transcript: String? = nil) -> AXUIElement? {
        func matches(_ element: AXUIElement) -> Bool {
            guard (axValue(element, kAXRoleAttribute) as? String) == kAXTextAreaRole,
                  let value = textValue(element) else { return false }
            guard let transcript else { return true }
            return !transcript.isEmpty && normalized(value).contains(normalized(transcript))
        }
        if let focused = focusedComposer(app), matches(focused) { return focused }
        if let originalComposer, matches(originalComposer) { return originalComposer }
        guard let window = axElement(axApp(app), kAXFocusedWindowAttribute) else { return nil }
        var nodes = [window]
        var candidates = [AXUIElement]()
        var visited = 0
        while let element = nodes.popLast(), visited < 1200 {
            visited += 1
            if matches(element) { candidates.append(element) }
            if let children = axValue(element, kAXChildrenAttribute) as? [AXUIElement] {
                nodes.append(contentsOf: children.reversed())
            }
        }
        logger.debug("Found \(candidates.count) composer candidates")
        return candidates.count == 1 ? candidates[0] : nil
    }

    private func newComposerText() -> String? {
        guard let target, sameWindow(target),
              let element = findComposer(target),
              let text = textValue(element),
              let originalText, text != originalText,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return text
    }

    private func waitForText() {
        guard phase == .transcribing || phase == .pending, target != nil,
              let stopTime, let deadline else { return }
        work?.cancel()
        work = nil
        let elapsed = Date().timeIntervalSince(stopTime)
        if elapsed >= 1.2, let completed = completedDictation() {
            let transcript = (completed.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !transcript.isEmpty {
                completedTranscript = transcript
                transcriptReady = true
                phase = .pending
                logger.notice("Nonempty Codex dictation completed")
                if sendRequested { send() }
                return
            }
            if elapsed >= 3 {
                logger.notice("Dictation completed with empty transcript; reset")
                reset()
                return
            }
        }
        if elapsed >= 3, completedDictation() == nil, newComposerText() != nil {
            transcriptReady = true
            phase = .pending
            if sendRequested { send() }
            return
        }
        if Date() >= deadline {
            logger.notice("Dictation timed out without a readable changed composer")
            reset()
            return
        }
        let item = DispatchWorkItem { [weak self] in self?.waitForText() }
        work = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: item)
    }

    private func send() {
        guard transcriptReady, let target, !target.isTerminated,
              NSWorkspace.shared.frontmostApplication?.processIdentifier == target.processIdentifier,
              sameWindow(target) else {
            logger.notice("Pending prompt no longer available; reset")
            reset()
            NSSound.beep()
            return
        }
        let composer: AXUIElement?
        if let completedTranscript {
            composer = findComposer(target, matching: completedTranscript)
        } else if newComposerText() != nil {
            composer = findComposer(target)
        } else {
            composer = nil
        }
        guard let composer else {
            logger.notice("Transcribed text not found in current composer; reset")
            reset()
            NSSound.beep()
            return
        }
        if let focused = focusedComposer(target), CFEqual(focused, composer) {
            postSend(to: target)
            return
        }
        phase = .sending
        refocusAndSend(composer, target: target, attemptsRemaining: 4)
    }

    private func refocusAndSend(_ composer: AXUIElement, target: NSRunningApplication, attemptsRemaining: Int) {
        guard phase == .sending,
              NSWorkspace.shared.frontmostApplication?.processIdentifier == target.processIdentifier,
              sameWindow(target),
              let text = textValue(composer),
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              completedTranscript.map({ normalized(text).contains(normalized($0)) }) ?? true else {
            reset()
            return
        }
        if let focused = focusedComposer(target), CFEqual(focused, composer) {
            postSend(to: target)
            return
        }
        guard attemptsRemaining > 0 else {
            logger.notice("Composer could not be refocused after retry; reset")
            reset()
            NSSound.beep()
            return
        }
        _ = AXUIElementSetAttributeValue(composer, kAXFocusedAttribute as CFString, kCFBooleanTrue)
        let item = DispatchWorkItem { [weak self] in
            self?.refocusAndSend(composer, target: target, attemptsRemaining: attemptsRemaining - 1)
        }
        work = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: item)
    }

    private func postSend(to target: NSRunningApplication) {
        logger.notice("Sending verified composer")
        Shortcut(key: 36, flags: []).tap(pid: target.processIdentifier)
        reset()
    }

    @objc private func reset() {
        work?.cancel()
        work = nil
        sendRequested = false
        transcriptReady = false
        completedTranscript = nil
        stopTime = nil
        deadline = nil
        recordingStartedAt = nil
        if phase == .recording, let target {
            Shortcut.parse(shortcutText)?.tap(pid: target.processIdentifier)
        }
        phase = .idle
        target = nil
        originalWindow = nil
        originalText = nil
        originalComposer = nil
    }

    @objc private func quit() {
        reset()
        receiver.stop()
        NSApp.terminate(nil)
    }

    func applicationWillTerminate(_ notification: Notification) {
        reset()
        receiver.stop()
    }
}

let app = NSApplication.shared
let delegate = App()
app.delegate = delegate
app.run()
