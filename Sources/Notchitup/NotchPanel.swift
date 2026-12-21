import AppKit
import Combine
import SwiftUI

private final class ShelfHostingView: NSHostingView<NotchView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@MainActor
final class NotchPanel: NSPanel {
    private let state: NotchState
    private var lastInside: TimeInterval = 0
    private let closeDelay: TimeInterval = 0.12
    /// Set by Escape, so the shelf stays shut until the pointer leaves the notch.
    private var heldShut = false
    private var tabWatch: AnyCancellable?

    /// Only the notes tab takes the keyboard. Elsewhere the app in front keeps it,
    /// so one-click paste lands there and not here.
    override var canBecomeKey: Bool { state.expanded && state.tab == .notes }

    init(screen: NSScreen) {
        let state = NotchState(screen: screen)
        self.state = state
        let frame = NSRect(
            x: screen.frame.midX - state.canvas.width / 2,
            y: screen.frame.maxY - state.canvas.height,
            width: state.canvas.width,
            height: state.canvas.height
        )
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        ignoresMouseEvents = true
        level = .statusBar + 1
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        contentView = ShelfHostingView(rootView: NotchView(state: state))
        setFrame(frame, display: true)
        state.playback.start()
        tabWatch = state.$tab.sink { [weak self] tab in
            // Leaving notes keeps the keyboard until the shelf has closed: handing it back means
            // hiding and reshowing the panel, which would flicker while the shelf is open.
            guard let self, tab == .notes, self.state.expanded else { return }
            // Opening the notes tab means typing next, so take the keyboard straight away.
            // canBecomeKey reads the tab, which is only updated after this sink runs.
            DispatchQueue.main.async { if self.canBecomeKey { self.makeKey() } }
        }
        state.clipboard.start()
    }

    var isOpen: Bool { state.expanded }

    /// Hands the keyboard back to the app in front, once the shelf has finished closing, so
    /// hiding and reshowing the panel only touches the black notch over the camera.
    private func releaseKeyboardAfterClosing() {
        guard isKeyWindow else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self, !self.state.expanded else { return }
            self.releaseKeyboard()
        }
    }

    private func releaseKeyboard() {
        guard isKeyWindow else { return }
        orderOut(nil)
        orderFrontRegardless()
        tuneGlass()
    }

    /// Takes the keyboard before a click is handled, so one click in a note places the cursor
    /// instead of only focusing the panel.
    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown, !isKeyWindow, canBecomeKey { makeKey() }
        // Command-Shift-Delete deletes the previous word, alongside the standard Option-Delete.
        if event.type == .keyDown, event.keyCode == 51,
           event.modifierFlags.intersection(.deviceIndependentFlagsMask) == [.command, .shift] {
            NSApp.sendAction(#selector(NSResponder.deleteWordBackward(_:)), to: nil, from: self)
            return
        }
        super.sendEvent(event)
    }

    /// Reapplies the glass settings. macOS rebuilds the glass when the shelf opens and whenever
    /// the panel takes or gives back the keyboard, which resets them to the stock frosted look.
    private func tuneGlass() {
        #if DEBUG
        for delay in [0.0, 0.05, 0.15, 0.4] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self, self.state.expanded else { return }
                GlassRefraction.prepare(in: self.contentView?.layer)
            }
        }
        #endif
    }

    override func becomeKey() {
        super.becomeKey()
        tuneGlass()
    }

    override func resignKey() {
        super.resignKey()
        tuneGlass()
    }

    override func cancelOperation(_ sender: Any?) {
        heldShut = true
        state.expanded = false
        releaseKeyboardAfterClosing()
    }

    func dismiss() {
        state.playback.stop()
        state.clipboard.stop()
        orderOut(nil)
    }

    func updateHover(at point: NSPoint, time: TimeInterval) {
        let size = state.expanded ? state.open : state.collapsed
        let depth = frame.maxY - point.y
        let inside = (0...size.height + 3).contains(depth) && abs(point.x - frame.midX) <= size.width / 2
        // Keep the menu bar and the transparent area around the shelf clickable. The open shelf
        // takes clicks and file drops everywhere but over the camera, where the pointer opens it.
        let overCamera = depth < state.compact.height && abs(point.x - frame.midX) <= state.compact.width / 2
        let interactive = inside && state.expanded && !overCamera && depth >= 0 && depth <= size.height
        if ignoresMouseEvents == interactive { ignoresMouseEvents = !interactive }

        if inside {
            lastInside = time
            guard !state.expanded, !heldShut else { return }
            state.tab = .home
            state.expanded = true
            tuneGlass()
        } else {
            heldShut = false
            // Stay open while typing a note, until the person clicks elsewhere or presses Escape.
            let typing = isKeyWindow && state.tab == .notes
            guard state.expanded, !typing, time - lastInside > closeDelay else { return }
            state.expanded = false
            releaseKeyboardAfterClosing()
        }
    }
}
