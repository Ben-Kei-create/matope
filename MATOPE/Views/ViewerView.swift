import SwiftUI

/// Full-screen, horizontally paged viewer. Pages are created lazily, so this
/// scales to thousands of words.
struct ViewerView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model

        GeometryReader { geo in
            let top = geo.safeAreaInsets.top + 44
            let bottom = geo.safeAreaInsets.bottom + model.adBarHeight + 30

            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 0) {
                        ForEach(model.orderedItems) { item in
                            ArtworkPageView(item: item, topInset: top, bottomInset: bottom)
                                .containerRelativeFrame([.horizontal, .vertical])
                                .id(item.id)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.paging)
                .scrollIndicators(.hidden)
                .scrollPosition(id: $model.currentID)
                .ignoresSafeArea()
                .simultaneousGesture(swipeUp)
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

    /// Upward swipe opens the meaning. Horizontal paging is left to the scroll view.
    private var swipeUp: some Gesture {
        DragGesture(minimumDistance: 24)
            .onEnded { value in
                let dy = value.translation.height
                let dx = value.translation.width
                if dy < -70, abs(dy) > abs(dx) * 1.4 {
                    model.showDetail()
                }
            }
    }
}
