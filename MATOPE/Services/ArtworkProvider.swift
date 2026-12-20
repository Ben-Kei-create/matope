import UIKit
import ImageIO

/// Loads artwork lazily, downsampled to the size it is shown at, with a
/// memory-bounded cache. Nothing is read at launch; only the visible page
/// and its neighbours are decoded.
final class ArtworkProvider: @unchecked Sendable {
    static let shared = ArtworkProvider()

    /// Pixel sizes used across the app.
    enum Size {
        static let page: CGFloat = 1400      // full-screen viewer
        static let thumbnail: CGFloat = 420  // gallery / collection tiles
        static let share: CGFloat = 1600     // exported images
    }

    private let cache = NSCache<NSString, UIImage>()
    private let queue = DispatchQueue(label: "matope.artwork", qos: .userInitiated, attributes: .concurrent)
    private let locator: AssetLocator

    init(locator: AssetLocator = .shared) {
        self.locator = locator
        cache.totalCostLimit = 160 * 1024 * 1024 // ~160 MB of decoded pixels
        cache.countLimit = 120
    }

    /// True if a file exists for this artwork name.
    func hasArtwork(named name: String?) -> Bool {
        guard let name else { return false }
        return locator.url(for: name, kind: .artwork) != nil
    }

    func cachedImage(named name: String, maxPixel: CGFloat) -> UIImage? {
        cache.object(forKey: key(name, maxPixel))
    }

    func image(named name: String, maxPixel: CGFloat) async -> UIImage? {
        if let hit = cachedImage(named: name, maxPixel: maxPixel) { return hit }
        return await withCheckedContinuation { continuation in
            queue.async {
                continuation.resume(returning: self.loadSync(named: name, maxPixel: maxPixel))
            }
        }
    }

    /// Synchronous load, used when rendering share images.
    func loadSync(named name: String, maxPixel: CGFloat) -> UIImage? {
        if let hit = cachedImage(named: name, maxPixel: maxPixel) { return hit }
        guard let url = locator.url(for: name, kind: .artwork),
              let image = Self.downsample(url: url, maxPixel: maxPixel) else { return nil }
        let cost = Int(image.size.width * image.size.height * image.scale * image.scale * 4)
        cache.setObject(image, forKey: key(name, maxPixel), cost: cost)
        return image
    }

    /// Warm the cache for pages next to the visible one.
    func prefetch(names: [String], maxPixel: CGFloat) {
        for name in names where cachedImage(named: name, maxPixel: maxPixel) == nil {
            guard hasArtwork(named: name) else { continue }
            queue.async { _ = self.loadSync(named: name, maxPixel: maxPixel) }
        }
    }

    func removeAll() { cache.removeAllObjects() }

    private func key(_ name: String, _ maxPixel: CGFloat) -> NSString {
        "\(name)@\(Int(maxPixel))" as NSString
    }

    /// Decodes straight to the target size (works for WebP, PNG, JPEG, HEIC).
    private static func downsample(url: URL, maxPixel: CGFloat) -> UIImage? {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions) else { return nil }
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ] as CFDictionary
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}
