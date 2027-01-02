import SwiftUI

/// A paper catalogue stamp for each released volume. Progress is derived from
/// current entitlements and existing viewing/study data, never from purchases alone.
struct CollectionPassportView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    private struct Volume: Identifiable {
        let number: Int
        let words: [Onomatopoeia]
        var id: Int { number }
    }

    private var volumes: [Volume] {
        let words = model.library.items(in: .main).filter { AppModel.mainVolume(for: $0) != nil }
        let grouped = Dictionary(grouping: words) { AppModel.mainVolume(for: $0) ?? 1 }
        return grouped.keys.sorted().map { Volume(number: $0, words: grouped[$0] ?? []) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Collection Passport")
                        .font(MatopeFont.serif(36, relativeTo: .largeTitle))
                        .accessibilityAddTraits(.isHeader)
                    Text("Visit words in each volume, then choose a volume in Study. Every completed volume earns a stamp.")
                        .font(MatopeFont.serif(16, italic: true))
                        .foregroundStyle(Paper.muted)
                    ForEach(volumes) { volume in
                        chapter(number: volume.number, words: volume.words)
                    }
                }
                .foregroundStyle(Paper.ink)
                .padding(22)
            }
            .background(Paper.background)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel("Close")
                }
                ToolbarItem(placement: .principal) {
                    Text("MATOPE").font(MatopeFont.monoFixed(12, bold: true)).tracking(4)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Paper.background, for: .navigationBar)
        }
        .paperScreen()
    }

    private func chapter(number: Int, words: [Onomatopoeia]) -> some View {
        let unlocked = words.filter { model.isUnlocked($0) }
        let visited = unlocked.filter { model.store.viewedIDs.contains($0.id) }
        let learned = unlocked.filter { model.study.card($0.id)?.isLearned == true }
        let next = unlocked.first { !model.store.viewedIDs.contains($0.id) }
        let stamped = words.count == 100 && learned.count == words.count
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Vol. \(number)")
                    .font(MatopeFont.serif(25))
                Spacer()
                Image(systemName: stamped ? "checkmark.seal.fill" : "seal")
                    .font(.system(size: 30, weight: .light))
                    .foregroundStyle(stamped ? Paper.ink : Paper.muted)
                    .accessibilityLabel(stamped ? "Volume stamp earned" : "Volume stamp not earned")
            }
            progress("Visited", count: visited.count, total: words.count)
            progress("Learned", count: learned.count, total: words.count)
            Text("Available: \(unlocked.count) / \(words.count)")
                .font(MatopeFont.mono(11))
                .foregroundStyle(Paper.muted)
            if let next {
                Button {
                    dismiss()
                    model.open(next)
                } label: {
                    Label("Next unseen word", systemImage: "arrow.right")
                        .font(MatopeFont.mono(12, bold: true))
                }
                .buttonStyle(.plain)
                .padding(.vertical, 8)
            }
        }
        .padding(16)
        .overlay(Rectangle().stroke(Paper.ink.opacity(0.2), lineWidth: 1))
    }

    private func progress(_ title: LocalizedStringKey, count: Int, total: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                Spacer()
                Text("\(count) / \(total)")
            }
            .font(MatopeFont.mono(12))
            ProgressView(value: Double(count), total: Double(max(1, total)))
                .tint(Paper.ink)
                .accessibilityLabel(Text(title))
                .accessibilityValue(Text("\(count) / \(total)"))
        }
    }
}
