import AppKit
import QuickLookThumbnailing
import SwiftUI

enum ShelfTab: CaseIterable {
    case home, files, clipboard, notes

    var icon: String {
        switch self {
        case .home: "house.fill"
        case .files: "tray.full.fill"
        case .clipboard: "list.clipboard.fill"
        case .notes: "note.text"
        }
    }

    var label: String {
        switch self {
        case .home: "Home"
        case .files: "File shelf"
        case .clipboard: "Clipboard history"
        case .notes: "Quick notes"
        }
    }
}

struct ShelfContent: View {
    @AppStorage("greetingName") private var greetingName = ""
    @ObservedObject var state: NotchState
    @ObservedObject private var playback: Playback
    @ObservedObject private var shelf: FileShelf
    @ObservedObject private var clipboard: ClipboardHistory
    @ObservedObject private var notes: QuickNotes
    @FocusState private var editingNote: Bool
    @State private var noteHeight: CGFloat = 18
    /// Picked once each time the shelf opens, so the greeting stays put while it is open.
    @State private var pick = Int.random(in: 0..<1_000)
    @State private var dropTargeted = false

    init(state: NotchState) {
        self.state = state
        playback = state.playback
        shelf = state.shelf
        clipboard = state.clipboard
        notes = state.notes
    }

    var body: some View {
        VStack(spacing: 0) {
            header
                .frame(height: state.compact.height)
            page
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.bottom, 10)
        }
        .padding(.horizontal, NotchShape.shoulder + 22)
        .foregroundStyle(.white)
        .contentShape(Rectangle())
        .dropDestination(for: URL.self) { urls, _ in
            shelf.add(urls)
            state.tab = .files
            return !urls.isEmpty
        } isTargeted: { targeted in
            dropTargeted = targeted
            if targeted { state.tab = .files }
        }
        .onAppear { shelf.prune() }
    }

    // MARK: Header, beside the camera

    private var header: some View {
        HStack(spacing: 0) {
            HStack(spacing: 4) {
                tabButton(.home)
                tabButton(.files)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Color.clear.frame(width: state.compact.width)
            HStack(spacing: 4) {
                tabButton(.clipboard)
                tabButton(.notes)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.top, 2)
    }

    private func tabButton(_ tab: ShelfTab) -> some View {
        let selected = state.tab == tab
        return Button { state.tab = tab } label: {
            Image(systemName: tab.icon)
                .font(.system(size: 11, weight: .semibold))
                .frame(width: 26, height: 20)
                .background(Capsule().fill(.white.opacity(selected ? 0.2 : 0)))
                .overlay(alignment: .topTrailing) {
                    if tab == .files, !shelf.files.isEmpty {
                        Circle().fill(.white).frame(width: 5, height: 5).offset(x: -3, y: 2)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(selected ? 1 : 0.6)
        .accessibilityLabel(tab.label)
        .help(tab.label)
    }

    private func smallButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(.plain)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.white.opacity(0.7))
    }

    // MARK: Pages

    @ViewBuilder
    private var page: some View {
        switch state.tab {
        case .home: home
        case .files: files
        case .clipboard: clipboardPage.onAppear { clipboard.refreshPasteAccess() }
        case .notes: notesPage
        }
    }

    @ViewBuilder
    private var home: some View {
        if let track = playback.track {
            PlayerView(track: track, commandFailed: playback.commandFailed, send: playback.send,
                       seek: playback.seek)
        } else if !playback.loading {
            TimelineView(.everyMinute) { context in
                // Soft greeting, with the time as the focal point.
                let time = Text(context.date.formatted(date: .omitted, time: .shortened))
                    .fontWeight(.medium)
                    .foregroundStyle(.white)
                    .monospacedDigit()
                let suffix = greetingName.isEmpty ? "" : ", " + greetingName
                Text("\(greeting(at: context.date))\(suffix) · \(time)")
                    .foregroundStyle(.white.opacity(0.72))
            }
            .font(.system(size: 24, weight: .light, design: .rounded))
            .tracking(0.3)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .shadow(color: .black.opacity(0.45), radius: 4, y: 1)
        }
    }

    @ViewBuilder
    private var files: some View {
        if shelf.files.isEmpty {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(.white.opacity(dropTargeted ? 0.9 : 0.35),
                              style: StrokeStyle(lineWidth: 1.2, dash: [5, 4]))
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(.white.opacity(dropTargeted ? 0.1 : 0)))
                .overlay {
                    VStack(spacing: 6) {
                        Image(systemName: "tray.and.arrow.down")
                            .font(.system(size: 22, weight: .light))
                        Text(dropTargeted ? "Drop to hold" : "Drag files here to hold them")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundStyle(.white.opacity(0.8))
                }
                .padding(.top, 4)
        } else {
            VStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(shelf.files, id: \.self) { url in
                            FileTile(url: url) { shelf.remove(url) }
                        }
                    }
                    .padding(.horizontal, 2)
                    .frame(maxHeight: .infinity)
                }
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(.white.opacity(dropTargeted ? 0.12 : 0)))
                HStack {
                    Spacer()
                    smallButton("Clear") { shelf.clear() }
                }
            }
        }
    }

    @ViewBuilder
    private var clipboardPage: some View {
        if clipboard.items.isEmpty {
            Text("Things you copy will show up here")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.white.opacity(0.7))
        } else {
            VStack(spacing: 4) {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 1) {
                        ForEach(clipboard.items) { item in
                            ClipRow(item: item) { clipboard.paste(item) }
                        }
                    }
                }
                HStack(spacing: 8) {
                    if !clipboard.canPaste {
                        Text(clipboard.notice ?? "Click copies only.")
                        Button("Turn on one-click paste") { clipboard.requestPasteAccess() }
                            .buttonStyle(.plain)
                            .underline()
                    }
                    Spacer()
                    smallButton("Clear") { clipboard.clear() }
                }
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.75))
            }
            .padding(.top, 4)
        }
    }

    private var notesPage: some View {
        // The editor is only as tall as its text, so the note sits centred on the page
        // and grows outwards as lines are added, scrolling once it fills the page.
        GeometryReader { page in
            TextEditor(text: $notes.text)
                .font(.system(size: 13))
                .multilineTextAlignment(.center)
                .scrollContentBackground(.hidden)
                .scrollIndicators(.never)
                .focused($editingNote)
                .frame(height: min(page.size.height, noteHeight))
                .frame(width: page.size.width, height: page.size.height)
                .background {
                    // Sizes the editor: the same text, wrapped the same way, never shown.
                    Text(measuredNote)
                        .font(.system(size: 13))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 5)
                        .frame(width: page.size.width)
                        .fixedSize(horizontal: false, vertical: true)
                        .hidden()
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { noteHeight = $0 + 2 }
                }
        }
        .overlay {
            if notes.text.isEmpty {
                Text("Jot something down…")
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.45))
                    .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if !notes.text.isEmpty {
                HStack(spacing: 12) {
                    smallButton("Copy") { notes.copy() }
                    smallButton("Clear") { notes.clear() }
                }
            }
        }
        // Clicking anywhere on the page starts typing, not only on the text itself.
        .contentShape(Rectangle())
        .onTapGesture { editingNote = true }
        .onAppear { DispatchQueue.main.async { editingNote = true } }
        .padding(.top, 4)
    }

    /// The note as Text lays it out. A trailing space keeps a final empty line's height.
    private var measuredNote: String {
        notes.text.isEmpty || notes.text.hasSuffix("\n") ? notes.text + " " : notes.text
    }

    private func greeting(at date: Date) -> String {
        let options: [String] = switch Calendar.current.component(.hour, from: date) {
        case 5..<9: [
            "Good morning", "Rise and shine", "Morning", "Top of the morning",
            "Up early", "Fresh start", "Coffee time", "Hello sunshine",
            "Early bird", "New day",
        ]
        case 9..<12: [
            "Good morning", "Morning", "Hope it's a good one", "Happy building",
            "Let's make it count", "Looking sharp", "Hey there", "Ready to roll",
            "In the zone", "Nice to see you",
        ]
        case 12..<14: [
            "Good afternoon", "Lunch time", "Halfway there", "Hey there",
            "Afternoon", "Fuel up", "Good to see you", "Keep it going",
        ]
        case 14..<17: [
            "Good afternoon", "Afternoon", "Keep it going", "Almost there",
            "Stay curious", "Nice work today", "Hey there", "Stretch break",
            "Tea time", "Going strong",
        ]
        case 17..<20: [
            "Good evening", "Evening", "Nice work today", "Time to unwind",
            "Welcome back", "Hope today was good", "Golden hour", "Hey there",
            "Wind down",
        ]
        case 20..<23: [
            "Good evening", "Evening", "Relax", "Cozy night",
            "Take it easy", "Hey there", "Quiet hours", "Well done today",
        ]
        default: [
            "Hello", "Up late", "Night owl", "Burning the midnight oil",
            "Still going", "Hey there", "Moonlight mode", "Quiet hours",
        ]
        }
        return options[pick % options.count]
    }
}

/// A held file: drag it out to drop it anywhere.
private struct FileTile: View {
    let url: URL
    let remove: () -> Void
    @State private var hovering = false
    @State private var thumbnail: CGImage?
    @Environment(\.displayScale) private var displayScale

    private let side: CGFloat = 46

    var body: some View {
        VStack(spacing: 4) {
            Group {
                if let thumbnail {
                    // A Quick Look preview, like Finder's, for images, PDFs, videos and documents.
                    Image(decorative: thumbnail, scale: displayScale)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                        .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
                } else {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                        .resizable()
                }
            }
            .frame(width: side, height: side)
            .task(id: url) { thumbnail = await Self.preview(of: url, side: side, scale: displayScale) }
            Text(url.lastPathComponent)
                .font(.system(size: 10, weight: .medium))
                .lineLimit(2)
                .truncationMode(.middle)
                .multilineTextAlignment(.center)
                .frame(height: 26, alignment: .top)
        }
        .frame(width: 74)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(.white.opacity(hovering ? 0.12 : 0)))
        .overlay(alignment: .topTrailing) {
            if hovering {
                Button(action: remove) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, .black.opacity(0.6))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Remove \(url.lastPathComponent)")
                .offset(x: -2, y: 2)
            }
        }
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onDrag { NSItemProvider(object: url as NSURL) }
        .help(url.lastPathComponent)
    }

    /// Asks Quick Look for a thumbnail. Returns nil when the file has nothing better than its icon.
    private static func preview(of url: URL, side: CGFloat, scale: CGFloat) async -> CGImage? {
        let request = QLThumbnailGenerator.Request(
            fileAt: url, size: CGSize(width: side, height: side), scale: scale,
            representationTypes: .thumbnail)
        return await withCheckedContinuation { continuation in
            QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { representation, _ in
                continuation.resume(returning: representation?.cgImage)
            }
        }
    }
}

/// A copied item: click it to paste it.
private struct ClipRow: View {
    let item: ClipItem
    let paste: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: paste) {
            HStack(spacing: 8) {
                if let image = item.image {
                    Image(nsImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 18, height: 18)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                } else {
                    Image(systemName: item.icon)
                        .font(.system(size: 11, weight: .medium))
                        .frame(width: 18)
                        .foregroundStyle(.white.opacity(0.6))
                }
                Text(item.preview)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 0)
                if hovering {
                    Text("Paste")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.7))
                }
            }
            .padding(.horizontal, 8)
            .frame(height: 24)
            .background(RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(.white.opacity(hovering ? 0.14 : 0)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityLabel("Paste \(item.preview)")
    }
}
