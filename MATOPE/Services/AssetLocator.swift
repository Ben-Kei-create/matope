import Foundation

/// Finds artwork, audio and data files by name.
///
/// Lookup order:
/// 1. Downloaded content (Application Support/MATOPEContent/<Kind>/) — for future add-on packs.
/// 2. The app bundle (Resources/<Kind>/ is copied into the bundle by Xcode).
///
/// Because files are found by name, adding or replacing an artwork, audio or
/// data file needs no Swift change.
final class AssetLocator: @unchecked Sendable {
    enum Kind: String {
        case artwork = "Artwork"
        case audio = "Audio"
        case data = "Data"

        var extensions: [String] {
            switch self {
            case .artwork: return ["webp", "png", "jpg", "jpeg", "heic"]
            case .audio: return ["m4a", "mp3", "aac", "wav", "caf"]
            case .data: return ["json"]
            }
        }
    }

    static let shared = AssetLocator()

    /// Where downloaded add-on content will live.
    let downloadedContentRoot: URL? = FileManager.default
        .urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
        .appendingPathComponent("MATOPEContent", isDirectory: true)

    private var cache: [String: URL] = [:]
    private var misses = Set<String>()
    private let lock = NSLock()

    func url(for name: String, kind: Kind) -> URL? {
        let key = "\(kind.rawValue)/\(name)"
        lock.lock()
        if let hit = cache[key] { lock.unlock(); return hit }
        if misses.contains(key) { lock.unlock(); return nil }
        lock.unlock()

        let found = search(name: name, kind: kind)

        lock.lock()
        if let found { cache[key] = found } else { misses.insert(key) }
        lock.unlock()
        return found
    }

    /// Call after new content has been downloaded.
    func invalidate() {
        lock.lock()
        cache.removeAll()
        misses.removeAll()
        lock.unlock()
    }

    private func search(name: String, kind: Kind) -> URL? {
        let fm = FileManager.default
        if let root = downloadedContentRoot {
            let dir = root.appendingPathComponent(kind.rawValue, isDirectory: true)
            for ext in kind.extensions {
                let candidate = dir.appendingPathComponent(name).appendingPathExtension(ext)
                if fm.fileExists(atPath: candidate.path) { return candidate }
            }
        }
        // Xcode may copy folder contents flat into the bundle, or keep the folders.
        let subdirectories: [String?] = [nil, kind.rawValue, "Resources/\(kind.rawValue)"]
        for ext in kind.extensions {
            for sub in subdirectories {
                if let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: sub) {
                    return url
                }
            }
        }
        return nil
    }
}
