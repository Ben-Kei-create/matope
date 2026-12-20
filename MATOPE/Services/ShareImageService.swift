import Photos
import SwiftUI
import UIKit

enum ShareFormat: String, CaseIterable, Identifiable {
    case square  // 1:1
    case story   // 9:16

    var id: String { rawValue }
    var title: String { self == .square ? "Square 1:1" : "Story 9:16" }
    var pixelSize: CGSize {
        self == .square ? CGSize(width: 1080, height: 1080) : CGSize(width: 1080, height: 1920)
    }
}

struct ShareImage: Identifiable {
    let id = UUID()
    let image: UIImage
    let title: String
}

@MainActor
enum ShareImageService {
    /// Renders the word as a stand-alone artwork image.
    static func render(_ item: Onomatopoeia, format: ShareFormat) -> UIImage? {
        let artwork = item.primaryArtworkName.flatMap {
            ArtworkProvider.shared.loadSync(named: $0, maxPixel: ArtworkProvider.Size.share)
        }
        let view = ShareArtworkView(item: item, format: format, artwork: artwork)
            .frame(width: format.pixelSize.width, height: format.pixelSize.height)
        let renderer = ImageRenderer(content: view)
        renderer.proposedSize = ProposedViewSize(format.pixelSize)
        renderer.scale = 1
        renderer.isOpaque = true
        return renderer.uiImage
    }
}

enum PhotoSaverError: LocalizedError {
    case notAllowed

    var errorDescription: String? {
        "MATOPE needs permission to add photos. You can allow it in Settings."
    }
}

enum PhotoSaver {
    static func save(_ image: UIImage) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { throw PhotoSaverError.notAllowed }
        try await PHPhotoLibrary.shared().performChanges {
            _ = PHAssetChangeRequest.creationRequestForAsset(from: image)
        }
    }
}
