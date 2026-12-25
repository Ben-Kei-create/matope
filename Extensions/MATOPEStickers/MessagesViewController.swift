import Messages
import SwiftUI
import UIKit

// MATOPE stickers in Messages.
//
// The first time, the sticker terms are shown and must be agreed to; until
// then no sticker can be sent. After that, the drawer shows the words the
// person keeps in MATOPE (♡) as stickers, drawn by the app into the shared folder.
// When the terms change, bump `StickerTerms.version` and everyone is asked again.

final class MessagesViewController: MSMessagesAppViewController {
    private var current: UIViewController?

    override func willBecomeActive(with conversation: MSConversation) {
        super.willBecomeActive(with: conversation)
        MatopeShared.registerFonts()
        showContent()
    }

    override func didTransition(to presentationStyle: MSMessagesAppPresentationStyle) {
        super.didTransition(to: presentationStyle)
        showContent()
    }

    private func showContent() {
        if StickerTerms.isAccepted {
            let index = StickerShelf.load()
            if index.isEmpty {
                show(UIHostingController(rootView: EmptyShelfView()))
            } else {
                show(StickerDrawerController(stickers: index, onShowTerms: { [weak self] in self?.showTerms(reviewing: true) }))
            }
        } else {
            showTerms(reviewing: false)
        }
    }

    private func showTerms(reviewing: Bool) {
        if presentationStyle == .compact { requestPresentationStyle(.expanded) }
        let view = StickerTermsView(reviewing: reviewing) { [weak self] in
            StickerTerms.accept()
            self?.requestPresentationStyle(.compact)
            self?.showContent()
        } onClose: { [weak self] in
            self?.showContent()
        }
        show(UIHostingController(rootView: view))
    }

    private func show(_ controller: UIViewController) {
        current?.willMove(toParent: nil)
        current?.view.removeFromSuperview()
        current?.removeFromParent()

        addChild(controller)
        controller.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(controller.view)
        NSLayoutConstraint.activate([
            controller.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            controller.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            controller.view.topAnchor.constraint(equalTo: view.topAnchor),
            controller.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        controller.didMove(toParent: self)
        current = controller
    }
}

// MARK: - Terms

enum StickerTerms {
    /// Raise when the text below changes in a way people should agree to again.
    static let version = 1
    private static let key = "matope.stickerTerms.acceptedVersion"

    static var isAccepted: Bool {
        MatopeShared.defaults.integer(forKey: key) >= version
    }

    static func accept() {
        MatopeShared.defaults.set(version, forKey: key)
        MatopeShared.defaults.set(Date(), forKey: key + ".date")
    }

    /// The sticker terms. Kept in step with docs/STICKER_TERMS.md.
    static var points: [String] { [
        String(localized: "MATOPE stickers are for personal messages between you and the people you talk to."),
        String(localized: "The artwork and designs belong to MATOPE. Please don't sell them, redistribute them as a set, or use them in ads, products or other commercial work."),
        String(localized: "Please don't use the stickers to harass, threaten or mislead anyone."),
        String(localized: "Stickers are made from words you've opened in MATOPE, and the ones you keep with ♡ come first. They stay on your device; MATOPE collects nothing when you send one."),
        String(localized: "These terms may change. If they do, we'll ask you to agree again before you send another sticker."),
    ] }
}

struct StickerTermsView: View {
    let reviewing: Bool
    let onAgree: () -> Void
    let onClose: () -> Void
    @State private var checked = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("MATOPE STICKERS")
                    .font(.custom("SpaceMono-Bold", size: 11))
                    .tracking(4)
                Text("Sticker Terms")
                    .font(.custom("InstrumentSerif-Regular", size: 34))
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(StickerTerms.points.enumerated()), id: \.offset) { index, point in
                        HStack(alignment: .top, spacing: 10) {
                            Text(String(format: "%02d", index + 1))
                                .font(.custom("SpaceMono-Regular", size: 11))
                                .foregroundStyle(.secondary)
                            Text(point)
                                .font(.custom("InstrumentSerif-Regular", size: 18))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                if reviewing {
                    Button("Close", action: onClose)
                        .font(.custom("SpaceMono-Bold", size: 13))
                        .padding(.top, 8)
                } else {
                    Toggle(isOn: $checked) {
                        Text("I've read and agree to the sticker terms.")
                            .font(.custom("InstrumentSerif-Regular", size: 18))
                    }
                    .padding(.top, 6)
                    Button {
                        onAgree()
                    } label: {
                        Text("Agree and Continue")
                            .font(.custom("SpaceMono-Bold", size: 13))
                            .tracking(1)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .foregroundStyle(Color(uiColor: .systemBackground))
                            .background(Color.primary.opacity(checked ? 1 : 0.25), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(!checked)
                }
            }
            .padding(24)
        }
    }
}

// MARK: - Drawer

enum StickerShelf {
    static func load() -> [MSSticker] {
        guard let folder = MatopeShared.folder?.appendingPathComponent("Stickers", isDirectory: true),
              let data = try? Data(contentsOf: folder.appendingPathComponent("index.json")),
              let index = try? JSONDecoder().decode(StickerIndex.self, from: data) else { return [] }
        return index.stickers.compactMap { sticker in
            try? MSSticker(contentsOfFileURL: folder.appendingPathComponent(sticker.file),
                           localizedDescription: sticker.label)
        }
    }
}

/// A small header (with the terms) above the standard sticker browser.
final class StickerDrawerController: UIViewController, MSStickerBrowserViewDataSource {
    private let stickers: [MSSticker]
    private let onShowTerms: () -> Void
    private let browser = MSStickerBrowserViewController(stickerSize: .regular)

    init(stickers: [MSSticker], onShowTerms: @escaping () -> Void) {
        self.stickers = stickers
        self.onShowTerms = onShowTerms
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("Not used") }

    override func viewDidLoad() {
        super.viewDidLoad()
        let header = UIHostingController(rootView: DrawerHeader(onShowTerms: onShowTerms))
        header.view.backgroundColor = .clear
        header.view.translatesAutoresizingMaskIntoConstraints = false

        browser.stickerBrowserView.dataSource = self
        browser.view.translatesAutoresizingMaskIntoConstraints = false

        addChild(header)
        addChild(browser)
        view.addSubview(header.view)
        view.addSubview(browser.view)
        NSLayoutConstraint.activate([
            header.view.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            header.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            header.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            header.view.heightAnchor.constraint(equalToConstant: 34),
            browser.view.topAnchor.constraint(equalTo: header.view.bottomAnchor),
            browser.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            browser.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            browser.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        header.didMove(toParent: self)
        browser.didMove(toParent: self)
        browser.stickerBrowserView.reloadData()
    }

    func numberOfStickers(in stickerBrowserView: MSStickerBrowserView) -> Int {
        stickers.count
    }

    func stickerBrowserView(_ stickerBrowserView: MSStickerBrowserView, stickerAt index: Int) -> MSSticker {
        stickers[index]
    }
}

private struct DrawerHeader: View {
    let onShowTerms: () -> Void

    var body: some View {
        HStack {
            Text("MATOPE")
                .font(.custom("SpaceMono-Bold", size: 11))
                .tracking(4)
            Spacer()
            Button("Terms", action: onShowTerms)
                .font(.custom("SpaceMono-Regular", size: 11))
        }
        .padding(.horizontal, 16)
        .frame(maxHeight: .infinity)
    }
}

private struct EmptyShelfView: View {
    var body: some View {
        VStack(spacing: 10) {
            Text("MATOPE")
                .font(.custom("SpaceMono-Bold", size: 12))
                .tracking(4)
            Text("Open MATOPE and keep words with ♡. They'll appear here as stickers.")
                .font(.custom("InstrumentSerif-Regular", size: 19))
                .multilineTextAlignment(.center)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
