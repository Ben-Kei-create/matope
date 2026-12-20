import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let store = model.store

        NavigationStack {
            Form {
                Section("Viewing order") {
                    Picker("Order", selection: Binding(get: { store.displayOrder },
                                                       set: { model.setDisplayOrder($0) })) {
                        ForEach(DisplayOrder.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    if store.displayOrder == .shuffled {
                        Button("Shuffle Again") { model.reshuffle() }
                    }
                }

                Section {
                    Picker("Speed", selection: Binding(get: { store.speechSpeed },
                                                       set: { store.setSpeechSpeed($0) })) {
                        ForEach(SpeechSpeed.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Toggle("Use recorded voice when available",
                           isOn: Binding(get: { store.preferRecordedAudio },
                                         set: { store.setPreferRecordedAudio($0) }))
                } header: {
                    Text("Voice")
                } footer: {
                    Text("Words are read by the Japanese system voice until recorded audio is added.")
                }

                Section("Progress") {
                    LabeledContent("Seen", value: "\(store.viewedIDs.count) of \(model.library.items.count)")
                    Button("Reset Seen Words", role: .destructive) { store.resetViewed() }
                }

                Section("Purchases") {
                    Button("Restore Purchases") {
                        Task { await model.purchases.restore() }
                    }
                }

                Section {
                    Text("Feel Japanese beyond words.")
                        .font(MatopeFont.serif(20, italic: true))
                    Text("Typefaces: Zen Kaku Gothic New, Zen Old Mincho, Zen Maru Gothic, Instrument Serif, Space Mono — SIL Open Font License 1.1.")
                        .font(MatopeFont.mono(10))
                        .foregroundStyle(.secondary)
                    if model.library.isSample {
                        Text("This build contains a sample word set.")
                            .font(MatopeFont.mono(10))
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("About MATOPE")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
