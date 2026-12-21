import Foundation

/// Files held on the notch. Only references are kept: nothing is copied or moved.
@MainActor
final class FileShelf: ObservableObject {
    @Published private(set) var files: [URL] = []

    func add(_ urls: [URL]) {
        for url in urls where url.isFileURL && !files.contains(url) {
            files.append(url)
        }
    }

    func remove(_ url: URL) {
        files.removeAll { $0 == url }
    }

    func clear() {
        files.removeAll()
    }

    /// Drops files that were moved or deleted elsewhere, such as dragged out into another folder.
    func prune() {
        let existing = files.filter { FileManager.default.fileExists(atPath: $0.path) }
        if existing.count != files.count { files = existing }
    }
}
