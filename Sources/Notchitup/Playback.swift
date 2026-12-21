import AppKit
import ImageIO

// Command IDs and microsecond timestamps follow MediaRemoteAdapter's stream format.
enum MediaCommand: Int {
    case play = 0, pause = 1, toggle = 2, next = 4, previous = 5
}

struct Track: Sendable {
    private struct Command: Decodable {
        let id: Int
        let enabled: Bool?
    }

    private struct Payload: Decodable {
        let bundleIdentifier, parentApplicationBundleIdentifier, title, artist, artworkData: String?
        let playing: Bool?
        let elapsedTimeMicros, timestampEpochMicros, durationMicros, playbackRate: Double?
        let supportedCommands: [Command]?
    }

    private struct Event: Decodable { let payload: Payload }

    let source: String
    let title: String?
    let artist: String?
    let cover: CGImage?
    let playing: Bool
    let duration: Double?
    private let elapsed, timestamp: Double?
    private let rate: Double
    private let commands: Set<Int>?

    init?(line: Data) {
        guard let data = try? JSONDecoder().decode(Event.self, from: line).payload,
              let source = data.parentApplicationBundleIdentifier ?? data.bundleIdentifier,
              let playing = data.playing else { return nil }
        self.source = source
        self.playing = playing
        title = data.title?.trimmingCharacters(in: .whitespacesAndNewlines)
        artist = data.artist?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard playing || title?.isEmpty == false else { return nil }
        commands = data.supportedCommands.map { Set($0.filter { $0.enabled == true }.map(\.id)) }
        elapsed = data.elapsedTimeMicros.map { $0 / 1e6 }
        timestamp = data.timestampEpochMicros.map { $0 / 1e6 }
        rate = playing ? (data.playbackRate ?? 1) : 0
        if let micros = data.durationMicros, micros > 0, micros < 1e15, elapsed != nil {
            duration = micros / 1e6
        } else {
            duration = nil
        }
        if let encoded = data.artworkData, let bytes = Data(base64Encoded: encoded),
           let image = CGImageSourceCreateWithData(bytes as CFData, nil) {
            cover = CGImageSourceCreateThumbnailAtIndex(image, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceThumbnailMaxPixelSize: 240,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCacheImmediately: true
            ] as CFDictionary)
        } else {
            cover = nil
        }
    }

    func position(at date: Date) -> Double {
        let delta = timestamp.map { max(0, date.timeIntervalSince1970 - $0) } ?? 0
        return min(duration ?? 0, max(0, (elapsed ?? 0) + delta * rate))
    }

    func supports(_ command: MediaCommand) -> Bool {
        commands?.contains(command.rawValue) ?? true
    }

    /// Whether the player accepts a new position (MediaRemote's seek command, ID 24).
    var canSeek: Bool {
        duration != nil && (commands?.contains(24) ?? true)
    }

    var playPause: MediaCommand {
        let explicit: MediaCommand = playing ? .pause : .play
        return supports(explicit) ? explicit : .toggle
    }
}

@MainActor
final class Playback: ObservableObject {
    @Published private(set) var track: Track?
    @Published private(set) var showWings = false
    private var pauseTimeout: Task<Void, Never>?
    private var reconnect: Task<Void, Never>?
    @Published private(set) var loading = false
    @Published private(set) var commandFailed = false
    private var stream: Process?

    private func update(_ next: Track?) {
        track = next
        loading = false
        commandFailed = false
        if next == nil || next?.playing == true {
            pauseTimeout?.cancel()
            pauseTimeout = nil
            showWings = next != nil
        } else if showWings && pauseTimeout == nil {
            // Give a brief pause a visual resting state, then clear the menu bar.
            pauseTimeout = Task { [weak self] in
                try? await Task.sleep(for: .seconds(5))
                guard !Task.isCancelled else { return }
                self?.showWings = false
                self?.pauseTimeout = nil
            }
        }
    }

    private func adapter(_ arguments: [String]) -> Process? {
        guard let script = Bundle.main.path(forResource: "mediaremote-adapter", ofType: "pl"),
              let frameworks = Bundle.main.privateFrameworksPath else { return nil }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        process.arguments = [script, frameworks + "/MediaRemoteAdapter.framework"] + arguments
        return process
    }

    func start() {
        guard stream == nil, let process = adapter([
            "stream", "--no-diff", "--micros", "--debounce=60", "--allow-missing-title"
        ]) else { return }
        let pipe = Pipe()
        process.standardOutput = pipe
        do { try process.run() } catch { return }
        stream = process
        loading = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            if self?.stream === process { self?.loading = false }
        }

        // Artwork can span many pipe reads. Decode whole lines off the UI thread.
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let reader = pipe.fileHandleForReading
            var buffer = Data()
            // A fixed-length read can wait for the next song before delivering
            // the last part of this one. Consume whatever is in the pipe now.
            while true {
                let chunk = reader.availableData
                if chunk.isEmpty { break }
                var start = chunk.startIndex
                while let end = chunk[start...].firstIndex(of: 10) {
                    buffer.append(chunk[start..<end])
                    let track = Track(line: buffer)
                    buffer.removeAll(keepingCapacity: true)
                    start = end + 1
                    DispatchQueue.main.async { [weak self] in
                        guard let self, self.stream === process else { return }
                        self.update(track)
                    }
                }
                buffer.append(chunk[start...])
            }
            DispatchQueue.main.async { [weak self] in
                guard let self, self.stream === process else { return }
                self.stop()
                self.reconnect = Task { [weak self] in
                    try? await Task.sleep(for: .seconds(5))
                    if !Task.isCancelled { self?.start() }
                }
            }
        }
    }

    func stop() {
        reconnect?.cancel()
        reconnect = nil
        if let stream, stream.isRunning { stream.terminate() }
        stream = nil
        update(nil)
    }

    func seek(to seconds: Double) {
        guard stream != nil, track?.canSeek == true,
              let process = adapter(["seek", String(Int64(max(0, seconds) * 1e6))]) else { return }
        try? process.run()
    }

    func send(_ command: MediaCommand) {
        guard let stream, track?.supports(command) == true,
              let process = adapter(["send", String(command.rawValue)]) else { return }
        commandFailed = false
        process.terminationHandler = { [weak self] result in
            guard result.terminationStatus != 0 else { return }
            DispatchQueue.main.async {
                if self?.stream === stream { self?.commandFailed = true }
            }
        }
        do { try process.run() } catch { commandFailed = true }
    }
}
