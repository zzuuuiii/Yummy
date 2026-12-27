import Foundation

/// Network requests that leave nothing on disk. The shared session keeps a cache and a database in two folders of ~/Library.
enum Net {
    static let session = URLSession(configuration: .ephemeral)

    /// Removes what earlier versions left there.
    static func removeOldFiles() {
        let fm = FileManager.default
        guard let id = Bundle.main.bundleIdentifier, let library = fm.urls(for: .libraryDirectory, in: .userDomainMask).first else { return }
        let cache = library.appendingPathComponent("Caches/\(id)", isDirectory: true)
        for name in ["Cache.db", "Cache.db-shm", "Cache.db-wal", "fsCachedData"] { try? fm.removeItem(at: cache.appendingPathComponent(name)) }
        rmdir(cache.path) // only if nothing else is in it
        try? fm.removeItem(at: library.appendingPathComponent("HTTPStorages/\(id)", isDirectory: true))
    }
}
