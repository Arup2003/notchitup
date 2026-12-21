import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var panel: NotchPanel?
    private var statusItem: NSStatusItem?
    private var timer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "macbook", accessibilityDescription: "Notchitup")
        let menu = NSMenu()
        menu.addItem(withTitle: "Greeting Name…", action: #selector(editGreetingName), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Notchitup", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.menu = menu
        statusItem = item
        NSApp.mainMenu = Self.editMenu()
        configurePanel()
        schedule(interval: Self.fastInterval)
    }

    @objc private func editGreetingName() {
        let alert = NSAlert()
        alert.messageText = "Greeting Name"
        alert.informativeText = "Leave blank to show the greeting without a name."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.usesSingleLineMode = true
        field.stringValue = UserDefaults.standard.string(forKey: "greetingName") ?? ""
        alert.accessoryView = field
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        NSApp.activate()
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let name = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        UserDefaults.standard.set(name, forKey: "greetingName")
    }

    /// A menu bar app shows no menus, but its Edit menu still gives the notes field
    /// the standard shortcuts: undo, redo, cut, copy, paste and select all.
    private static func editMenu() -> NSMenu {
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        let redo = edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        edit.addItem(.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        let item = NSMenuItem()
        item.submenu = edit
        let main = NSMenu()
        main.addItem(item)
        return main
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        configurePanel()
    }

    func applicationWillTerminate(_ notification: Notification) {
        panel?.dismiss()
    }

    private func configurePanel() {
        panel?.dismiss()
        guard let screen = NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 })
                ?? NSScreen.screens.first else { return }
        let panel = NotchPanel(screen: screen)
        panel.orderFrontRegardless()
        self.panel = panel
    }

    // Poll the pointer without taking focus or needing input monitoring permission:
    // quickly near the notch, and slowly while the pointer is far from it.
    private static let fastInterval: TimeInterval = 1.0 / 30
    private static let slowInterval: TimeInterval = 1.0 / 5

    private func schedule(interval: TimeInterval) {
        timer?.invalidate()
        let timer = Timer(timeInterval: interval, target: self, selector: #selector(updateHover),
                          userInfo: nil, repeats: true)
        timer.tolerance = interval * 0.2
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    @objc private func updateHover() {
        guard let panel else { return }
        let point = NSEvent.mouseLocation
        panel.updateHover(at: point, time: ProcessInfo.processInfo.systemUptime)
        // Near means the top 300pt of the screen, within 500pt either side of the notch,
        // so the fast rate is already running by the time the pointer reaches it.
        let near = panel.isOpen
            || (panel.frame.maxY - point.y < 300 && abs(point.x - panel.frame.midX) < 500)
        let interval = near ? Self.fastInterval : Self.slowInterval
        if timer?.timeInterval != interval { schedule(interval: interval) }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.setActivationPolicy(.accessory)
app.delegate = delegate
// Route a build restart through applicationWillTerminate so the stream exits too.
signal(SIGTERM, SIG_IGN)
let termination = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
termination.setEventHandler { NSApp.terminate(nil) }
termination.resume()
app.run()
