import Foundation

actor CacheStore {
    private let directory: URL

    init(directory: URL) {
        self.directory = directory
    }

    func clearAll() throws {
        guard FileManager.default.fileExists(atPath: directory.path) else { return }
        try FileManager.default.removeItem(at: directory)
    }
}
