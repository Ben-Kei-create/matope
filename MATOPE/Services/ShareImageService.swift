import LinkPresentation
import Photos
import SwiftUI
import UIKit

enum ShareFormat: String, CaseIterable, Identifiable {
    case square  // 1:1
    case story   // 9:16

    var id: String { rawValue }
    var title: String { self == .square ? String(localized: "Square 1:1") : String(localized: "Story 9:16") }
    var pixelSize: CGSize {
        self == .square ? CGSize(width: 1080, height: 1080) : CGSize(width: 1080, height: 1920)
    }
}

struct ShareImage: Identifiable {
    let id = UUID()
    let image: UIImage
    /// Caption, e.g. "ゴロゴロ (goro goro): Thunder rumbling. Found in MATOPE".
    let title: String
    /// App Store page (or the website until the app has one).
    var link: URL? = nil

    /// The image, then the caption with the link. Apps that take text use the
    /// caption; Photos and image-only apps just take the picture.
    var activityItems: [Any] {
        var text = title
        if let link { text += " " + link.absoluteString }
        return [ShareImageItem(image: image, title: title), text]
    }
}

/// Gives the share sheet a title and preview for the image.
final class ShareImageItem: NSObject, UIActivityItemSource {
    let image: UIImage
    let title: String

    init(image: UIImage, title: String) {
        self.image = image
        self.title = title
    }

    func activityViewControllerPlaceholderItem(_ activityViewController: UIActivityViewController) -> Any {
        image
    }

    func activityViewController(_ activityViewController: UIActivityViewController,
                                itemForActivityType activityType: UIActivity.ActivityType?) -> Any? {
        image
    }

    func activityViewController(_ activityViewController: UIActivityViewController,
                                subjectForActivityType activityType: UIActivity.ActivityType?) -> String {
        title
    }

    func activityViewControllerLinkMetadata(_ activityViewController: UIActivityViewController) -> LPLinkMetadata? {
        let metadata = LPLinkMetadata()
        metadata.title = title
        metadata.imageProvider = NSItemProvider(object: image)
        return metadata
    }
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
        String(localized: "MATOPE needs permission to add photos. You can allow it in Settings.")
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
