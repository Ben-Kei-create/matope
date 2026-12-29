import StoreKit
import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.requestReview) private var requestReview

    @State private var showPaywall = false
    @State private var restoring = false
    @State private var restoreNotice: String?
    @State private var confirmResetSeen = false
    @State private var confirmClearCollection = false

    var body: some View {
        let store = model.store
        let info = model.appInfo

        NavigationStack {
            Form {
                languageSection
                viewingSection(store)
                soundSection(store)
                voiceSection
                feelSection(store)

                Section {
                    Picker("Appearance", selection: Binding(get: { store.appearance },
                                                            set: { store.setAppearance($0) })) {
                        ForEach(AppAppearance.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("Appearance")
                } footer: {
                    Text("For the gallery, collection and settings. Each artwork always keeps its own colours.")
                }

                purchasesSection

                if model.rewardedAds.isAvailable || model.showsBanner {
                    Section {
                        LabeledContent("Ad tracking", value: TrackingConsent.statusTitle)
                        Button("Change in iOS Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                        }
                        if model.rewardedAds.privacyOptionsRequired {
                            Button("Ad Privacy Choices") {
                                Task { await model.rewardedAds.presentPrivacyOptions() }
                            }
                        }
                    } header: {
                        Text("Privacy")
                    } footer: {
                        Text("These settings decide whether ads in MATOPE can be personalised. MATOPE works the same either way.")
                    }
                }

                supportSection(info)
                legalSection(info)
                dataSection(store)

                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Feel Japanese beyond words.")
                            .font(MatopeFont.serif(20, italic: true))
                        if model.library.isSample {
                            Text("This build contains a sample word set.")
                                .font(MatopeFont.mono(10))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                    LabeledContent("Version", value: AppInfo.versionString)
                } header: {
                    Text("About MATOPE")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Paper.background)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .font(MatopeFont.mono(13, bold: true))
                }
            }
            .toolbarBackground(Paper.background, for: .navigationBar)
            .sheet(isPresented: $showPaywall) { PaywallView().environment(model) }
            .confirmationDialog("Mark every word as unseen?", isPresented: $confirmResetSeen, titleVisibility: .visible) {
                Button("Reset Seen Words", role: .destructive) { store.resetViewed() }
            } message: {
                Text("The small “new” dots come back in the gallery. Your collection stays.")
            }
            .confirmationDialog("Empty your collection?", isPresented: $confirmClearCollection, titleVisibility: .visible) {
                Button("Remove All Favorites", role: .destructive) { store.clearFavorites() }
            } message: {
                Text("This removes all \(store.favorites.count) favorites. It can't be undone.")
            }
        }
        .paperScreen()
    }

    // MARK: Sections

    /// Meanings, explanations and example translations. The app's own words
    /// follow the iPhone's language (per-app language in iOS Settings).
    private var languageSection: some View {
        Section {
            Picker("Meanings", selection: Binding(get: { model.meaningLanguage },
                                                  set: { model.setMeaningLanguage($0) })) {
                ForEach(MeaningLanguage.allCases) { Text(verbatim: $0.nativeName).tag($0) }
            }
            Button("App Language") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
        } header: {
            Text("Language")
        } footer: {
            Text("Meanings, explanations and example translations are shown in this language. The Japanese stays the same. Buttons and labels follow your iPhone's language; App Language opens iOS Settings, where MATOPE can have its own.")
        }
    }

    private func viewingSection(_ store: UserLibraryStore) -> some View {
        Section {
            Picker("Collection", selection: Binding(get: { model.selectedCollection },
                                                    set: { model.setCollection($0) })) {
                ForEach(WordCollection.allCases) { Text($0.title).tag($0) }
            }
            Picker("Order", selection: Binding(get: { store.displayOrder },
                                               set: { model.setDisplayOrder($0) })) {
                ForEach(DisplayOrder.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            if store.displayOrder == .shuffled {
                Button("Shuffle Again") { model.reshuffle() }
            }
            Toggle("Start screen at launch", isOn: Binding(get: { store.showsStartScreen },
                                                           set: { store.setShowsStartScreen($0) }))
        } header: {
            Text("Viewing")
        } footer: {
            Text("Turn off the start screen to go straight to the word you saw last.")
        }
    }

    private func soundSection(_ store: UserLibraryStore) -> some View {
        Section {
            Toggle("Pronounce on tap", isOn: Binding(get: { store.pronounceOnTap },
                                                     set: { store.setPronounceOnTap($0) }))
            Toggle("Play in silent mode", isOn: Binding(get: { store.playsInSilentMode },
                                                        set: { store.setPlaysInSilentMode($0) }))
            Picker("Speed", selection: Binding(get: { store.speechSpeed },
                                               set: { store.setSpeechSpeed($0) })) {
                ForEach(SpeechSpeed.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            Toggle("Use recorded voice when available",
                   isOn: Binding(get: { store.preferRecordedAudio },
                                 set: { store.setPreferRecordedAudio($0) }))
        } header: {
            Text("Sound")
        } footer: {
            Text("Words without a recording are read by the Japanese system voice. For a better system voice, download a Japanese voice in iOS Settings › Accessibility › Spoken Content.")
        }
    }

    /// Trencherd is free; Barney and Carla open with any purchase. Picking a
    /// voice plays the current word in it.
    private var voiceSection: some View {
        let active = model.activeVoice
        let unlocked = model.canChoosePaidVoices
        return Section {
            ForEach(PronunciationVoice.allCases) { voice in
                let available = voice.isFree || unlocked
                Button {
                    if available { model.chooseVoice(voice) } else { showPaywall = true }
                } label: {
                    HStack {
                        Text(voice.title)
                            .foregroundStyle(available ? Color.primary : Color.secondary)
                        Spacer()
                        if voice == active {
                            Image(systemName: "checkmark")
                                .foregroundStyle(Color.accentColor)
                        } else if !available {
                            Image(systemName: "lock.fill")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(voice.title)
                .accessibilityValue(voice == active ? String(localized: "Selected") : (available ? "" : String(localized: "Locked")))
                .accessibilityHint(available ? String(localized: "Plays the current word in this voice.") : String(localized: "Opens the store."))
            }
        } header: {
            Text("Voice")
        } footer: {
            Text(unlocked
                 ? "Choose who reads each word. You'll hear the current word in the new voice."
                 : "Barney and Carla come with any purchase.")
        }
        .disabled(!model.store.preferRecordedAudio)
    }

    private func feelSection(_ store: UserLibraryStore) -> some View {
        Section {
            Toggle("Haptics", isOn: Binding(get: { store.hapticsEnabled },
                                            set: { store.setHapticsEnabled($0) }))
            if WordHaptics.isSupported {
                Toggle("Feel each word", isOn: Binding(get: { store.wordHapticsEnabled },
                                                       set: { value in
                                                           store.setWordHapticsEnabled(value)
                                                           if value, let item = model.currentItem {
                                                               model.feel(item, force: true)
                                                           }
                                                       }))
                    .disabled(!store.hapticsEnabled)
            }
            Toggle("Reduce motion", isOn: Binding(get: { store.reduceMotion },
                                                  set: { store.setReduceMotion($0) }))
        } header: {
            Text("Feel")
        } footer: {
            Text(WordHaptics.isSupported
                 ? "Feel each word: every word has its own vibration, like a heartbeat for ドキドキ. Reduce motion also turns on by itself when it's on in iOS Settings."
                 : "Reduce motion also turns on by itself when it's on in iOS Settings.")
        }
    }

    private var purchasesSection: some View {
        Section {
            LabeledContent("Words open",
                           value: String(localized: "\(model.library.items.count - model.lockedCount) of \(model.library.items.count)"))
            Button(model.paywallEntryTitle) { showPaywall = true }
            Button {
                restoring = true
                restoreNotice = nil
                Task {
                    switch await model.purchases.restore() {
                    case .restored: restoreNotice = String(localized: "Purchases restored.")
                    case .nothingToRestore: restoreNotice = String(localized: "No earlier purchases were found for this Apple ID.")
                    case .failed: restoreNotice = model.purchases.errorMessage
                    }
                    restoring = false
                }
            } label: {
                HStack {
                    Text("Restore Purchases")
                    Spacer()
                    if restoring { ProgressView() }
                }
            }
            .disabled(restoring)
        } header: {
            Text("Words and Purchases")
        } footer: {
            if let restoreNotice { Text(restoreNotice) }
        }
    }

    private func supportSection(_ info: AppInfo) -> some View {
        Section("Support") {
            if let mail = info.contactMail() {
                Button {
                    openURL(mail)
                } label: {
                    Label("Contact & Feedback", systemImage: "envelope")
                }
            }
            Button {
                if let url = info.writeReview { openURL(url) } else { requestReview() }
            } label: {
                Label("Rate MATOPE", systemImage: "star")
            }
            if let page = info.appStorePage {
                ShareLink(item: page, subject: Text("MATOPE"),
                          message: Text("Japanese onomatopoeia as art.")) {
                    Label("Share MATOPE", systemImage: "square.and.arrow.up")
                }
            }
            if let site = info.website {
                Link(destination: site) { Label("Website", systemImage: "globe") }
            }
        }
    }

    private func legalSection(_ info: AppInfo) -> some View {
        Section("Legal") {
            if let privacy = info.privacyPolicy {
                Link("Privacy Policy", destination: privacy)
            }
            if let terms = info.terms {
                Link("Terms of Use", destination: terms)
            }
            NavigationLink("Acknowledgements") { AcknowledgementsView() }
        }
    }

    private func dataSection(_ store: UserLibraryStore) -> some View {
        Section {
            LabeledContent("Seen", value: String(localized: "\(store.viewedIDs.count) of \(model.library.items.count)"))
            LabeledContent("In your collection", value: "\(store.favorites.count)")
            Button("Reset Seen Words", role: .destructive) { confirmResetSeen = true }
                .disabled(store.viewedIDs.isEmpty)
            Button("Empty Collection", role: .destructive) { confirmClearCollection = true }
                .disabled(store.favorites.isEmpty)
        } header: {
            Text("Your Data")
        } footer: {
            Text("Your favorites and history stay on this iPhone, and there's no account. Ads are provided by Google; see the Privacy Policy.")
        }
    }
}

/// Font licences and credits.
struct AcknowledgementsView: View {
    private let fonts = [
        ("Zen Kaku Gothic New", "© 2022 The Zen Kaku Gothic Project Authors"),
        ("Zen Old Mincho", "© 2021 The Zen Old Mincho Project Authors"),
        ("Zen Maru Gothic", "© 2021 The Zen Maru Gothic Project Authors"),
        ("Instrument Serif", "© 2022 The Instrument Serif Project Authors"),
        ("Space Mono", "© 2016 The Space Mono Project Authors")
    ]

    var body: some View {
        List {
            Section {
                ForEach(fonts, id: \.0) { font in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(font.0).font(MatopeFont.serif(18))
                        Text(font.1).font(MatopeFont.mono(10)).foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("Typefaces")
            } footer: {
                Text("All typefaces are from Google Fonts and used under the SIL Open Font License 1.1. The licence texts are included in the app.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Paper.background)
        .navigationTitle("Acknowledgements")
        .navigationBarTitleDisplayMode(.inline)
    }
}
