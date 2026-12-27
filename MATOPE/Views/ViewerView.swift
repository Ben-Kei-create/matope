import SwiftUI

/// Full-screen, horizontally paged viewer. Pages are created lazily, so this
/// scales to thousands of words.
struct ViewerView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    /// iOS Reduce Motion, or the app's own Reduce Motion setting.
    private var reduceMotion: Bool { systemReduceMotion || model.store.reduceMotion }
    /// How far the page lifts while the person drags upward (a hint that the meaning is below).
    @GestureState(resetTransaction: Transaction(animation: .spring(duration: 0.35, bounce: 0.3)))
    private var lift: CGFloat = 0
    /// Pause the ambient field while a full-screen cover hides the viewer.
    var ambientPaused: Bool = false

    var body: some View {
        @Bindable var model = model

        GeometryReader { geo in
            let top = geo.safeAreaInsets.top + 44
            let bottom = geo.safeAreaInsets.bottom + model.adBarHeight + 30

            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 0) {
                        ForEach(model.orderedItems) { item in
                            ArtworkPageView(item: item, topInset: top, bottomInset: bottom,
                                            ambientPaused: ambientPaused)
                                .containerRelativeFrame([.horizontal, .vertical])
                                .id(item.id)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.paging)
                .scrollIndicators(.hidden)
                .scrollPosition(id: $model.currentID)
                .offset(y: lift)
                .ignoresSafeArea()
                .simultaneousGesture(swipeUp)
                .matopeHaptic(.selection, trigger: model.currentID)
                .onAppear {
                    if let id = model.currentID { proxy.scrollTo(id) }
                }
                .onChange(of: model.jumpRequest) { _, request in
                    guard let request else { return }
                    proxy.scrollTo(request.id)
                }
                .onChange(of: model.currentID, initial: true) { _, id in
                    model.didShow(id)
                }
            }
        }
    }

    /// Upward swipe opens the meaning; pulling down shows the related words.
    /// Horizontal paging (the next word) is left to the scroll view.
    private var swipeUp: some Gesture {
        DragGesture(minimumDistance: 24)
            .updating($lift) { value, state, _ in
                let dy = value.translation.height
                let dx = value.translation.width
                guard !reduceMotion, abs(dy) > abs(dx) * 1.4 else { return }
                // Follows the finger with resistance, up to 56 pt either way.
                state = dy < 0 ? -min(56, abs(dy) * 0.35) : min(56, dy * 0.35)
            }
            .onEnded { value in
                let dy = value.translation.height
                let dx = value.translation.width
                guard abs(dy) > abs(dx) * 1.4 else { return }
                if dy < -70 {
                    model.showDetail()
                } else if dy > 70 {
                    model.showRelated()
                }
            }
    }
}
