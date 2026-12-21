import AppKit

/// A scratchpad on the notch. Kept in memory only, so it is gone when the app quits.
@MainActor
final class QuickNotes: ObservableObject {
    @Published var text = ""

    func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    func clear() {
        text = ""
    }
}
