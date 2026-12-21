import SwiftUI

private struct Cover: View {
    let image: CGImage?
    let side: CGFloat

    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: 2).resizable().scaledToFill()
            } else {
                LinearGradient(colors: [Color.indigo, Color.purple.opacity(0.65)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                    .overlay {
                        Image(systemName: "music.note")
                            .font(.system(size: max(11, side * 0.36)))
                            .foregroundStyle(.white)
                    }
            }
        }
        .frame(width: side, height: side)
        .clipShape(RoundedRectangle(cornerRadius: max(4, side * 0.15), style: .continuous))
        .accessibilityHidden(true)
    }
}

struct CompactPlayer: View {
    let track: Track
    let camera: CGSize
    let wing: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let side = min(26, camera.height - 8)
        HStack(spacing: 0) {
            Cover(image: track.cover, side: side).frame(width: wing)
            Color.clear.frame(width: camera.width)
            EqualizerBars(playing: track.playing, still: reduceMotion)
                .frame(width: side, height: side * 0.8)
                .frame(width: wing)
        }
        .frame(height: camera.height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(track.title ?? "Now Playing")
        .accessibilityValue(track.playing ? "Playing" : "Paused")
    }
}

/// Five bouncing bars, animated by Core Animation in the window server: once started,
/// they move without the app redrawing or relaying out the notch on every frame.
private struct EqualizerBars: NSViewRepresentable {
    let playing: Bool
    let still: Bool

    func makeNSView(context: Context) -> BarsView { BarsView() }

    func updateNSView(_ view: BarsView, context: Context) {
        view.configure(playing: playing, still: still)
    }

    final class BarsView: NSView {
        private let bars = (0..<5).map { _ in CALayer() }
        private var playing = false
        private var still = false

        override init(frame: NSRect) {
            super.init(frame: frame)
            wantsLayer = true
            for bar in bars {
                bar.backgroundColor = NSColor.white.cgColor
                layer?.addSublayer(bar)
            }
        }

        required init?(coder: NSCoder) { nil }

        func configure(playing: Bool, still: Bool) {
            guard playing != self.playing || still != self.still else { return }
            self.playing = playing
            self.still = still
            needsLayout = true
        }

        override func viewDidChangeBackingProperties() {
            super.viewDidChangeBackingProperties()
            let scale = window?.backingScaleFactor ?? 2
            for bar in bars { bar.contentsScale = scale }
        }

        override func layout() {
            super.layout()
            let size = bounds.size
            let unit = size.width / 5
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            for (i, bar) in bars.enumerated() {
                let index = Double(i)
                // Each bar has its own speed and starting point, so they never move in step.
                let speed = 5 + index * 0.8
                let phase = index * 1.9
                let resting = playing && still ? 0.62 + 0.36 * sin(phase) : 0.16
                bar.removeAllAnimations()
                bar.cornerRadius = unit * 0.3
                bar.bounds = CGRect(x: 0, y: 0, width: unit * 0.6, height: size.height * resting)
                bar.position = CGPoint(x: (CGFloat(i) + 0.5) * unit, y: size.height / 2)
                guard playing && !still else { continue }

                // Swing between 26% and 98% of the height, easing like a sine wave.
                let half = Double.pi / speed
                let bounce = CABasicAnimation(keyPath: "bounds.size.height")
                bounce.fromValue = size.height * 0.26
                bounce.toValue = size.height * 0.98
                bounce.duration = half
                bounce.autoreverses = true
                bounce.repeatCount = .infinity
                bounce.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                bounce.timeOffset = phase / speed
                bounce.isRemovedOnCompletion = false
                bar.add(bounce, forKey: "bounce")
            }
            CATransaction.commit()
        }
    }
}

struct PlayerView: View {
    let track: Track
    let commandFailed: Bool
    let send: (MediaCommand) -> Void
    let seek: (Double) -> Void

    /// Where the person is dragging the progress bar, from 0 to 1.
    @State private var scrubbing: Double?
    /// A position just sent to the player, shown until the player reports it back.
    @State private var pendingSeek: (seconds: Double, sent: Date)?

    private var sourceName: String {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: track.source)
        else { return "Now Playing" }
        return url.deletingPathExtension().lastPathComponent
    }

    var body: some View {
        HStack(spacing: 18) {
            Cover(image: track.cover, side: 88)
                .shadow(color: .black.opacity(0.28), radius: 5, y: 2)

            VStack(alignment: .leading, spacing: 3) {
                Text(track.title.flatMap { $0.isEmpty ? nil : $0 } ?? sourceName)
                    .font(.system(size: 16, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.76))
                if let duration = track.duration {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        progress(position(at: context.date, duration: duration), duration)
                    }
                }
                HStack(spacing: 18) {
                    control(.previous, "backward.fill", "Previous track")
                    control(track.playPause, track.playing ? "pause.fill" : "play.fill",
                            track.playing ? "Pause" : "Play", size: 21)
                    control(.next, "forward.fill", "Next track")
                }
                .frame(maxWidth: .infinity)
            }
            .lineLimit(1)
            .frame(width: 258)
            .shadow(color: .black.opacity(0.45), radius: 2, y: 1)
        }
    }

    private var subtitle: String {
        if commandFailed { return "Player couldn’t perform this action" }
        if let artist = track.artist, !artist.isEmpty { return artist }
        return track.title?.isEmpty == false ? sourceName : (track.playing ? "Playing" : "Paused")
    }

    private func position(at date: Date, duration: Double) -> Double {
        if let scrubbing { return scrubbing * duration }
        if let pendingSeek, date.timeIntervalSince(pendingSeek.sent) < 2 {
            let reported = track.position(at: date)
            // Once the player reports the new spot, follow it again.
            if abs(reported - pendingSeek.seconds) > 2 {
                return min(duration, pendingSeek.seconds + date.timeIntervalSince(pendingSeek.sent))
            }
        }
        return track.position(at: date)
    }

    private func control(_ command: MediaCommand, _ icon: String, _ label: String,
                         size: CGFloat = 16) -> some View {
        Button { send(command) } label: {
            Image(systemName: icon)
                .font(.system(size: size, weight: .medium))
                .frame(width: 38, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!track.supports(command))
        .opacity(track.supports(command) ? 1 : 0.35)
        .accessibilityLabel(label)
        .help(label)
    }

    private func progress(_ elapsed: Double, _ duration: Double) -> some View {
        HStack(spacing: 7) {
            Text(clock(elapsed))
            Scrubber(value: elapsed / duration, enabled: track.canSeek) { scrubbing = $0 } onEnd: { fraction in
                let seconds = fraction * duration
                scrubbing = nil
                pendingSeek = (seconds, Date())
                seek(seconds)
            }
            .accessibilityLabel("Playback position")
            .accessibilityValue(clock(elapsed))
            Text(clock(duration))
        }
        .font(.system(size: 10, weight: .medium).monospacedDigit())
        .foregroundStyle(.white.opacity(0.85))
        .padding(.top, 3)
    }

    private func clock(_ seconds: Double) -> String {
        let s = Int(seconds)
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60)
                         : String(format: "%d:%02d", s / 60, s % 60)
    }
}

/// A thin bar to click or drag along, which thickens under the pointer.
private struct Scrubber: View {
    let value: Double
    var enabled = true
    let onChange: (Double) -> Void
    let onEnd: (Double) -> Void
    @State private var hovering = false
    @State private var dragging = false

    var body: some View {
        GeometryReader { proxy in
            let width = max(1, proxy.size.width)
            let thick = enabled && (hovering || dragging)
            Capsule().fill(.white.opacity(0.25))
                .overlay(alignment: .leading) {
                    Capsule().fill(.white)
                        .frame(width: width * min(1, max(0, value)))
                }
                .frame(height: thick ? 5 : 3)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        guard enabled else { return }
                        dragging = true
                        onChange(min(1, max(0, drag.location.x / width)))
                    }
                    .onEnded { drag in
                        guard enabled else { return }
                        dragging = false
                        onEnd(min(1, max(0, drag.location.x / width)))
                    })
                .animation(.easeOut(duration: 0.12), value: thick)
        }
        .frame(height: 12)
        .onHover { hovering = $0 }
    }
}
