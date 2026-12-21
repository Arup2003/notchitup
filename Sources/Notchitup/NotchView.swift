import SwiftUI

@MainActor
final class NotchState: ObservableObject {
    let playback = Playback()
    let shelf = FileShelf()
    let clipboard = ClipboardHistory()
    let notes = QuickNotes()
    @Published var expanded = false
    @Published var tab: ShelfTab = .home
    let compact: CGSize
    let open = CGSize(width: 460, height: 152)
    let canvas = CGSize(width: 540, height: 190)
    let surface: CGSize
    let shading: CGImage?

    var wingWidth: CGFloat { min(44, compact.height + 8) }
    var collapsed: CGSize {
        CGSize(width: compact.width + (playback.showWings ? 2 * wingWidth : 0),
               height: compact.height)
    }

    init(screen: NSScreen) {
        if let left = screen.auxiliaryTopLeftArea,
           let right = screen.auxiliaryTopRightArea, screen.safeAreaInsets.top > 0 {
            compact = CGSize(width: right.minX - left.maxX + 4,
                             height: screen.safeAreaInsets.top)
        } else {
            compact = CGSize(width: 126, height: 24)
        }
        // Cache the contour once per display, outside the spring animation.
        surface = CGSize(width: open.width + 2 * NotchShape.shoulder, height: open.height)
        shading = NotchGradient(camera: compact, surface: surface).render(scale: screen.backingScaleFactor)
    }
}

struct NotchView: View {
    @ObservedObject var state: NotchState
    @ObservedObject private var playback: Playback
    @ObservedObject private var clipboard: ClipboardHistory
    @State private var showCopied = false
    @State private var hideCopied: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(state: NotchState) {
        self.state = state
        self.playback = state.playback
        self.clipboard = state.clipboard
    }

    private var scale: CGSize {
        if state.expanded { return CGSize(width: 1, height: 1) }
        return collapsedScale
    }

    private var collapsedScale: CGSize {
        CGSize(
            width: state.collapsed.width / state.open.width,
            height: state.compact.height / state.open.height
        )
    }

    var body: some View {
        // Resizing the glass invalidates its backdrop filter. Transform the finished surface instead.
        GlassShelf(expanded: state.expanded, shading: state.shading, collapsedScale: collapsedScale)
            .frame(width: state.surface.width, height: state.surface.height)
            .shadow(color: .black.opacity(state.expanded ? 0.24 : 0), radius: 9, y: 5)
            .overlay {
                if state.expanded {
                    ShelfContent(state: state)
                }
            }
            .scaleEffect(scale, anchor: .top)
            .frame(width: state.canvas.width, height: state.canvas.height, alignment: .top)
            // Keep compact artwork square while the glass scales independently.
            .overlay(alignment: .top) {
                if !state.expanded, playback.showWings, let track = playback.track {
                    CompactPlayer(track: track, camera: state.compact, wing: state.wingWidth)
                        .transition(.opacity)
                }
            }
            // A small confirmation that drops out of the closed notch after each copy.
            .overlay(alignment: .top) {
                if showCopied && !state.expanded {
                    CopiedPill()
                        .padding(.top, state.compact.height + 6)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .onChange(of: clipboard.copies) {
                guard !state.expanded else { return }
                hideCopied?.cancel()
                withAnimation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.78)) {
                    showCopied = true
                }
                hideCopied = Task {
                    try? await Task.sleep(for: .seconds(1.3))
                    guard !Task.isCancelled else { return }
                    withAnimation(reduceMotion ? nil : .easeIn(duration: 0.2)) { showCopied = false }
                }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: playback.showWings)
            .animation(reduceMotion ? nil : .spring(response: 0.30, dampingFraction: 0.86),
                       value: state.expanded)
    }
}

private struct CopiedPill: View {
    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 11, weight: .semibold))
            Text("Copied")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 11)
        .padding(.vertical, 5)
        .background(Capsule().fill(.black))
        .overlay(Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 0.8))
        .shadow(color: .black.opacity(0.3), radius: 6, y: 2)
        .accessibilityElement(children: .combine)
    }
}
