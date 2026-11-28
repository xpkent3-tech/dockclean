import AppKit
import Carbon.HIToolbox
import ServiceManagement

// MARK: - Settings

enum Settings {
    private static let d = UserDefaults.standard
    // Never listed: quitting these makes no sense.
    static let never: Set<String> = ["com.apple.finder", Bundle.main.bundleIdentifier ?? "com.kentdaniel.dockclean"]

    static var keep: Set<String> {
        get { Set(d.stringArray(forKey: "keep") ?? ["com.anthropic.claudefordesktop"]) }
        set { d.set(Array(newValue).sorted(), forKey: "keep") }
    }
    // Default shortcut: control + option + command + K
    static var keyCode: UInt32 {
        get { UInt32(d.object(forKey: "keyCode") as? Int ?? kVK_ANSI_K) }
        set { d.set(Int(newValue), forKey: "keyCode") }
    }
    static var modifiers: UInt32 {
        get { UInt32(d.object(forKey: "modifiers") as? Int ?? (controlKey | optionKey | cmdKey)) }
        set { d.set(Int(newValue), forKey: "modifiers") }
    }
    static var keyLabel: String {
        get { d.string(forKey: "keyLabel") ?? "K" }
        set { d.set(newValue, forKey: "keyLabel") }
    }
    static var shortcutText: String {
        let m = Int(modifiers)
        var s = ""
        if m & controlKey != 0 { s += "⌃" }
        if m & optionKey != 0 { s += "⌥" }
        if m & shiftKey != 0 { s += "⇧" }
        if m & cmdKey != 0 { s += "⌘" }
        return s + keyLabel
    }
}

// MARK: - Apps

func openApps() -> [NSRunningApplication] {
    NSWorkspace.shared.runningApplications
        .filter { $0.activationPolicy == .regular && !Settings.never.contains($0.bundleIdentifier ?? "") }
        .sorted { ($0.localizedName ?? "").localizedCaseInsensitiveCompare($1.localizedName ?? "") == .orderedAscending }
}

func appKey(_ app: NSRunningApplication) -> String {
    app.bundleIdentifier ?? app.localizedName ?? "pid-\(app.processIdentifier)"
}

// MARK: - Global hotkey (Carbon, needs no Accessibility permission)

final class HotKey {
    private var ref: EventHotKeyRef?
    var action: () -> Void = {}

    init() {
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, data in
            Unmanaged<HotKey>.fromOpaque(data!).takeUnretainedValue().action()
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), nil)
    }

    @discardableResult
    func register() -> Bool {
        unregister()
        let id = EventHotKeyID(signature: OSType(0x444B_434C), id: 1)
        return RegisterEventHotKey(Settings.keyCode, Settings.modifiers, id, GetApplicationEventTarget(), 0, &ref) == noErr
    }

    func unregister() {
        if let ref { UnregisterEventHotKey(ref) }
        ref = nil
    }
}

// MARK: - Picker panel

final class Panel: NSPanel {
    var onCancel: () -> Void = {}
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { onCancel() }
}

final class Picker: NSObject {
    private var panel: Panel?
    private var rows: [(NSButton, NSRunningApplication)] = []
    private var quitButton: NSButton!

    var isVisible: Bool { panel?.isVisible ?? false }

    func show() {
        let panel = build()
        self.panel = panel
        NSApp.activate(ignoringOtherApps: true)
        panel.center()
        panel.makeKeyAndOrderFront(nil)
    }

    func close() {
        panel?.orderOut(nil)
        panel = nil
    }

    func build() -> Panel {
        close()
        let keep = Settings.keep
        rows = openApps().map { app in
            let box = NSButton(checkboxWithTitle: "  " + (app.localizedName ?? appKey(app)), target: self, action: #selector(toggled))
            box.state = keep.contains(appKey(app)) ? .off : .on
            if let icon = app.icon?.copy() as? NSImage {
                icon.size = NSSize(width: 20, height: 20)
                let title = NSMutableAttributedString()
                let attachment = NSTextAttachment()
                attachment.image = icon
                attachment.bounds = NSRect(x: 0, y: -5, width: 20, height: 20)
                title.append(NSAttributedString(string: " "))
                title.append(NSAttributedString(attachment: attachment))
                title.append(NSAttributedString(string: "  " + (app.localizedName ?? appKey(app))))
                title.addAttributes([.font: NSFont.systemFont(ofSize: 13), .foregroundColor: NSColor.labelColor],
                                    range: NSRange(location: 0, length: title.length))
                box.attributedTitle = title
            }
            box.widthAnchor.constraint(equalToConstant: 220).isActive = true
            return (box, app)
        }

        let heading = NSTextField(labelWithString: "Quit these apps?")
        heading.font = .boldSystemFont(ofSize: 15)
        let hint = NSTextField(labelWithString: "Unticked apps stay open, and are remembered.")
        hint.font = .systemFont(ofSize: 11)
        hint.textColor = .secondaryLabelColor

        // Two columns so a long list still fits on screen.
        let half = (rows.count + 1) / 2
        let columns = [rows.prefix(half), rows.dropFirst(half)].map { slice -> NSStackView in
            let col = NSStackView(views: slice.map { $0.0 })
            col.orientation = .vertical
            col.alignment = .leading
            col.spacing = 6
            col.widthAnchor.constraint(equalToConstant: 220).isActive = true
            return col
        }
        let grid = NSStackView(views: columns)
        grid.alignment = .top
        grid.spacing = 12

        let cancel = NSButton(title: "Cancel (esc)", target: self, action: #selector(cancelled))
        quitButton = NSButton(title: "", target: self, action: #selector(confirm))
        quitButton.keyEquivalent = "\r"
        let buttons = NSStackView(views: [NSView(), cancel, quitButton])
        buttons.spacing = 8

        let root = NSStackView(views: [heading, hint, grid, buttons])
        root.orientation = .vertical
        root.alignment = .leading
        root.spacing = 12
        root.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        root.translatesAutoresizingMaskIntoConstraints = false
        buttons.widthAnchor.constraint(equalTo: grid.widthAnchor).isActive = true

        let panel = Panel(contentRect: .zero, styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: false)
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.onCancel = { [weak self] in self?.close() }
        let content = NSView()
        content.addSubview(root)
        NSLayoutConstraint.activate([
            root.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            root.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            root.topAnchor.constraint(equalTo: content.topAnchor),
            root.bottomAnchor.constraint(equalTo: content.bottomAnchor),
        ])
        panel.contentView = content
        panel.setContentSize(root.fittingSize)
        updateCount()
        return panel
    }

    private func updateCount() {
        let n = rows.filter { $0.0.state == .on }.count
        quitButton.title = "Quit \(n) app\(n == 1 ? "" : "s") ⏎"
        quitButton.isEnabled = n > 0
    }

    @objc private func toggled(_ sender: NSButton) {
        guard let row = rows.first(where: { $0.0 === sender }) else { return }
        var keep = Settings.keep
        if sender.state == .on { keep.remove(appKey(row.1)) } else { keep.insert(appKey(row.1)) }
        Settings.keep = keep
        updateCount()
    }

    @objc private func cancelled() { close() }

    @objc private func confirm() {
        // terminate() is the normal Quit: apps with unsaved work still ask before closing.
        let targets = rows.filter { $0.0.state == .on }.map { $0.1 }
        close()
        targets.forEach { $0.terminate() }
    }
}

// MARK: - Shortcut recorder

final class Recorder: NSObject {
    private var monitor: Any?

    func run() -> Bool {
        let alert = NSAlert()
        alert.messageText = "Press the new shortcut"
        alert.informativeText = "Current: \(Settings.shortcutText)\nInclude ⌘, ⌃ or ⌥."
        alert.addButton(withTitle: "Cancel")
        var changed = false
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let f = event.modifierFlags
            guard !f.intersection([.command, .control, .option]).isEmpty,
                  let chars = event.charactersIgnoringModifiers, !chars.isEmpty else { return event }
            var m = 0
            if f.contains(.command) { m |= cmdKey }
            if f.contains(.control) { m |= controlKey }
            if f.contains(.option) { m |= optionKey }
            if f.contains(.shift) { m |= shiftKey }
            Settings.keyCode = UInt32(event.keyCode)
            Settings.modifiers = UInt32(m)
            Settings.keyLabel = event.keyCode == UInt16(kVK_Space) ? "Space" : chars.uppercased()
            changed = true
            NSApp.abortModal()
            return nil
        }
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
        if let monitor { NSEvent.removeMonitor(monitor) }
        alert.window.orderOut(nil)
        return changed
    }
}

// MARK: - Menu bar app

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var item: NSStatusItem!
    private let hotKey = HotKey()
    private let picker = Picker()
    private var hotKeyOK = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "sparkles", accessibilityDescription: "DockClean")
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        hotKey.action = { [weak self] in
            guard let self else { return }
            self.picker.isVisible ? self.picker.close() : self.picker.show()
        }
        hotKeyOK = hotKey.register()
        NSLog("DockClean ready, shortcut %@, registered: %@", Settings.shortcutText, hotKeyOK ? "yes" : "no")
    }

    // Opening the app again (Spotlight, Finder) shows the picker.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        picker.show()
        return false
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ action: Selector) -> NSMenuItem {
            let i = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            i.target = self
            return i
        }
        _ = add("Clean Dock…  (\(Settings.shortcutText))", #selector(clean))
        if !hotKeyOK { menu.addItem(withTitle: "Shortcut is taken, choose another", action: nil, keyEquivalent: "") }
        menu.addItem(.separator())
        _ = add("Change Shortcut…", #selector(changeShortcut))
        add("Open at Login", #selector(toggleLogin)).state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(.separator())
        _ = add("Quit DockClean", #selector(quitSelf))
    }

    @objc private func clean() { picker.show() }

    @objc private func changeShortcut() {
        picker.close()
        hotKey.unregister()
        _ = Recorder().run()
        hotKeyOK = hotKey.register()
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch {
            NSApp.activate(ignoringOtherApps: true)
            NSAlert(error: error).runModal()
        }
    }

    @objc private func quitSelf() { NSApp.terminate(nil) }
}

// MARK: - Entry

let app = NSApplication.shared
let args = CommandLine.arguments

// Dry run: print what the picker would tick. Quits nothing.
if args.contains("--list") {
    for a in openApps() { print(Settings.keep.contains(appKey(a)) ? "keep " : "quit ", a.localizedName ?? "?", appKey(a)) }
    exit(0)
}
// Render the picker to a PNG without showing it. Quits nothing.
if let i = args.firstIndex(of: "--snapshot"), i + 1 < args.count {
    let picker = Picker()
    let panel = picker.build()
    let view = panel.contentView!
    // Off screen, so the checkboxes draw their real state without appearing to the user.
    panel.setFrameOrigin(NSPoint(x: -20000, y: -20000))
    panel.orderFrontRegardless()
    RunLoop.current.run(until: Date().addingTimeInterval(0.5))
    view.wantsLayer = true
    view.layoutSubtreeIfNeeded()
    view.effectiveAppearance.performAsCurrentDrawingAppearance {
        view.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
    }
    let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
    view.cacheDisplay(in: view.bounds, to: rep)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: args[i + 1]))
    exit(0)
}

let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
