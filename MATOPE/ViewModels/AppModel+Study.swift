import Foundation

/// Study mode: which words can be studied and where each one stands.
/// Only open words take part (free, earned by day or video, or bought);
/// locked words join by themselves once they open.
extension AppModel {
    /// Catalogue volumes are based on main word IDs, not purchase state or artwork files.
    static func mainVolume(for item: Onomatopoeia) -> Int? {
        guard item.collection == .main, let number = Int(item.id), number > 0 else { return nil }
        return (number - 1) / 100 + 1
    }

    var studyVolumeOptions: [Int] {
        guard selectedCollection == .main else { return [] }
        return Set(collectionItems.compactMap(Self.mainVolume(for:))).sorted()
    }

    /// Never apply a main volume to Dialects/Kango or a missing volume.
    var activeStudyVolume: Int? {
        guard let volume = study.focusedVolume, studyVolumeOptions.contains(volume) else { return nil }
        return volume
    }

    /// Open words in the chosen scope and volume, in curated order.
    var studyPool: [Onomatopoeia] {
        let volume = activeStudyVolume
        let open = collectionItems.filter { item in
            isUnlocked(item) && (volume == nil || Self.mainVolume(for: item) == volume)
        }
        switch study.scope {
        case .all:
            return open
        case .collection:
            return open.filter { store.isFavorite($0.id) }
        }
    }

    /// Words already studied whose review time has come, oldest first.
    func studyDueItems(now: Date = Date()) -> [Onomatopoeia] {
        studyPool
            .compactMap { item in study.card(item.id).map { (item, $0) } }
            .filter { $0.1.due <= now }
            .sorted { $0.1.due < $1.1.due }
            .map(\.0)
    }

    /// Words never studied. Ones the person has already looked at come first.
    var studyNewItems: [Onomatopoeia] {
        let fresh = studyPool.filter { study.card($0.id) == nil }
        let seen = fresh.filter { store.viewedIDs.contains($0.id) }
        let unseen = fresh.filter { !store.viewedIDs.contains($0.id) }
        return seen + unseen
    }

    var studyLearnedCount: Int {
        studyPool.filter { study.card($0.id)?.isLearned == true }.count
    }

    var studyStartedCount: Int {
        studyPool.filter { study.card($0.id) != nil }.count
    }

    /// Reviews coming up after today: (by the end of tomorrow, within 7 days).
    func studyForecast(now: Date = Date()) -> (tomorrow: Int, week: Int) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let endOfTomorrow = calendar.date(byAdding: .day, value: 2, to: today) ?? now
        let endOfWeek = calendar.date(byAdding: .day, value: 8, to: today) ?? now
        var tomorrow = 0
        var week = 0
        for item in studyPool {
            guard let card = study.card(item.id), card.due > now else { continue }
            if card.due < endOfTomorrow { tomorrow += 1 }
            if card.due < endOfWeek { week += 1 }
        }
        return (tomorrow, week)
    }

    /// The soonest review still to come.
    func studyNextDue(now: Date = Date()) -> Date? {
        studyPool.compactMap { study.card($0.id)?.due }.filter { $0 > now }.min()
    }

    /// Open words that make good wrong answers: same category first, then any,
    /// never one whose English meaning matches the right answer.
    func studyDistractors(for item: Onomatopoeia, count: Int = 3) -> [Onomatopoeia] {
        let open = library.items.filter { isUnlocked($0) && $0.id != item.id }
        let answer = item.primaryTranslation.lowercased()
        var usedMeanings: Set<String> = [answer]
        var picked: [Onomatopoeia] = []

        func take(from candidates: [Onomatopoeia]) {
            for candidate in candidates.shuffled() where picked.count < count {
                let meaning = candidate.primaryTranslation.lowercased()
                guard !meaning.isEmpty, !usedMeanings.contains(meaning),
                      candidate.japanese != item.japanese else { continue }
                usedMeanings.insert(meaning)
                picked.append(candidate)
            }
        }

        let categories = Set(item.categoryIds)
        take(from: open.filter { !categories.isDisjoint(with: $0.categoryIds) })
        if picked.count < count { take(from: open) }
        return picked
    }
}
