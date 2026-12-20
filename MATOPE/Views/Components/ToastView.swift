import SwiftUI

struct ToastView: View {
    let message: String

    var body: some View {
        Text(message)
            .font(MatopeFont.mono(12))
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.black.opacity(0.82), in: Capsule())
            .transition(.move(edge: .top).combined(with: .opacity))
    }
}

/// UIActivityViewController for the share sheet.
struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
