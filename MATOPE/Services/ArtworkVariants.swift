import Foundation

/// Some words have more than one finished illustration: "01520_01" and an
/// alternate "01520_01b" (then "_01c", "_01d"). Each launch shows one of them,
/// picked at random but kept for the whole launch, so the gallery, the page,
/// the meaning sheet and shared images always agree.
///
/// Adding an alternate needs no data change: drop `<name>b.webp` next to the
/// artwork and it joins the draw.
enum ArtworkVariants {
    /// Suffixes looked for after the base name, in order. The search stops at
    /// the first one that's missing.
    static let suffixes = ["b", "c", "d"]

    /// Changes every launch, so each launch can show a different picture.
    private static let launchSeed = UInt64.random(in: .min ... .max)

    private static let lock = NSLock()
    private static var chosen: [String: String] = [:]

    /// The base name and its alternates that exist on disk.
    static func candidates(for name: String, locator: AssetLocator = .shared) -> [String] {
        var names = [name]
        for suffix in suffixes {
            let alternate = name + suffix
            guard locator.url(for: alternate, kind: .artwork) != nil else { break }
            names.append(alternate)
        }
        return names
    }

    /// The picture to show for `name` during this launch.
    static func pick(_ name: String) -> String {
        lock.lock()
        if let hit = chosen[name] { lock.unlock(); return hit }
        lock.unlock()

        let names = candidates(for: name)
        let choice = names.count > 1 ? names[index(for: name, count: names.count, seed: launchSeed)] : name

        lock.lock()
        // Another thread may have picked first; keep its choice.
        let result = chosen[name] ?? choice
        chosen[name] = result
        lock.unlock()
        return result
    }

    /// Stable index for a name and seed (FNV-1a, so it doesn't depend on Swift's
    /// per-process hashing).
    static func index(for name: String, count: Int, seed: UInt64) -> Int {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325 ^ seed
        for byte in name.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01b3
        }
        return Int(hash % UInt64(count))
    }
}
