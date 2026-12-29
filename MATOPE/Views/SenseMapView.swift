import SwiftUI

/// Every word as a dot on a map of how it feels: soft to hard, sound to manner,
/// and a band below for feelings and everything else.
///
/// - Tap a dot: the word's name pops up (and you feel its vibration).
/// - Tap the same dot again: the word opens in the viewer.
/// - Open words are dots in their own colours; locked words are rings; words
///   still to come are faint specks. Opening words (video or purchase) lights
///   them up, so the map grows, and new ones bloom on the next visit.
struct SenseMapView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion

    @State private var entries: [Entry] = []
    @State private var selectedID: String?
    @State private var zoom: CGFloat = 1
    @State private var zoomAtGestureStart: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var offsetAtGestureStart: CGSize = .zero
    @State private var showPaywall = false
    /// Words lit since the last visit; they bloom when the map opens.
    @State private var bloomIDs: Set<String> = []
    @State private var bloomStart: Date?
    @State private var selectionTick = 0

    static let minZoom: CGFloat = 1
    static let maxZoom: CGFloat = 5
    /// From this zoom on, open words show their names.
    static let labelZoom: CGFloat = 1.9
    static let bloomLength: TimeInterval = 1.8

    struct Entry: Identifiable {
        enum Status { case lit, locked, upcoming }
        let id: String
        let item: Onomatopoeia?
        let point: SenseMap.Point
        let state: Status
    }

    private var reduceMotion: Bool { systemReduceMotion || model.store.reduceMotion }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 0) {
                header
                GeometryReader { geo in
                    mapArea(size: geo.size)
                }
                legend
            }
            .background(Paper.background)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Paper.background, for: .navigationBar)
            .toolbar { toolbar }
        }
        .paperScreen()
        .onAppear { refresh(bloom: true) }
        .onChange(of: model.purchases.unlockedPackIDs) { _, _ in refresh(bloom: true) }
        .onChange(of: model.store.rewardedVideoCount) { _, _ in refresh(bloom: true) }
        .sheet(isPresented: $showPaywall, onDismiss: { refresh(bloom: true) }) {
            PaywallView().environment(model)
        }
        .matopeHaptic(.selection, trigger: selectionTick)
    }

    // MARK: Header and legend

    private var header: some View {
        let lit = entries.filter { $0.state == .lit }.count
        let inApp = entries.filter { $0.state != .upcoming }.count
        return VStack(alignment: .leading, spacing: 6) {
            Text("The Sense Map")
                .font(MatopeFont.serif(36, relativeTo: .largeTitle))
                .foregroundStyle(Paper.ink)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 10) {
                Text("感覚マップ  ·  \(lit) OF \(inApp) LIT")
                    .font(MatopeFont.mono(10, bold: true))
                    .tracking(3)
                    .foregroundStyle(Paper.muted)
                    .contentTransition(.numericText())
                if !bloomIDs.isEmpty {
                    Text("+\(bloomIDs.count) NEW")
                        .font(MatopeFont.mono(10, bold: true))
                        .tracking(2)
                        .foregroundStyle(Paper.background)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Paper.ink, in: Capsule())
                        .transition(.opacity)
                }
            }
            ProgressView(value: Double(lit), total: Double(max(inApp, 1)))
                .tint(Paper.ink)
                .scaleEffect(x: 1, y: 0.5, anchor: .center)
                .padding(.top, 2)
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .padding(.bottom, 8)
        .animation(.easeOut(duration: 0.4), value: bloomIDs)
    }

    private var legend: some View {
        VStack(spacing: 10) {
            HStack(spacing: 16) {
                legendItem(filled: true, text: "Open")
                legendItem(filled: false, text: "Locked")
                HStack(spacing: 6) {
                    Circle().fill(Paper.muted.opacity(0.35)).frame(width: 4, height: 4)
                    Text("To come")
                }
                Spacer()
                Text(selectedID == nil ? "Tap a dot" : "Tap again to open")
                    .foregroundStyle(Paper.muted)
            }
            .font(MatopeFont.mono(10))
            .foregroundStyle(Paper.ink)
            if model.lockedCount > 0 {
                Button {
                    model.unlockFocusID = selectedEntry.flatMap { $0.state == .locked ? $0.id : nil }
                    model.ensureAdsPrepared()
                    showPaywall = true
                } label: {
                    Text("Light up more words")
                        .font(MatopeFont.mono(12, bold: true))
                        .tracking(1)
                        .foregroundStyle(Paper.background)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Paper.ink, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 12)
    }

    private func legendItem(filled: Bool, text: LocalizedStringKey) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(filled ? Paper.ink : Color.clear)
                .overlay(Circle().stroke(Paper.ink.opacity(filled ? 0 : 0.6), lineWidth: 1))
                .frame(width: 8, height: 8)
            Text(text)
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button { dismiss() } label: { Image(systemName: "xmark") }
                .accessibilityLabel("Close")
        }
        ToolbarItem(placement: .principal) {
            Text("MATOPE").font(MatopeFont.monoFixed(12, bold: true)).tracking(4)
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button { setZoom(zoom / 1.6) } label: { Image(systemName: "minus.magnifyingglass") }
                .disabled(zoom <= Self.minZoom)
                .accessibilityLabel("Zoom out")
            Button { setZoom(zoom * 1.6) } label: { Image(systemName: "plus.magnifyingglass") }
                .disabled(zoom >= Self.maxZoom)
                .accessibilityLabel("Zoom in")
        }
    }

    // MARK: Map

    private func mapArea(size: CGSize) -> some View {
        let layout = SenseMapLayout(size: size)
        return ZStack(alignment: .topLeading) {
            TimelineView(.animation(paused: bloomStart == nil || reduceMotion)) { timeline in
                Canvas { context, _ in
                    drawBackdrop(in: &context, layout: layout, size: size)
                    drawDots(in: &context, layout: layout, size: size, now: timeline.date)
                }
            }
            if let entry = selectedEntry, let item = entry.item {
                callout(entry: entry, item: item, at: screen(layout.position(of: entry.point), size: size), size: size)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .contentShape(Rectangle())
        .gesture(SimultaneousGesture(magnify(size: size), pan(size: size)))
        .onTapGesture(coordinateSpace: .local) { location in
            tapped(at: location, layout: layout, size: size)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Sense Map")
        .accessibilityChildren {
            ForEach(entries.filter { $0.state != .upcoming }) { entry in
                if let item = entry.item {
                    Button(entry.state == .lit ? "\(item.japanese), \(item.primaryTranslation)" : "\(item.japanese), locked") {
                        open(entry)
                    }
                }
            }
        }
    }

    /// Map coordinates to the screen, with the current zoom and pan.
    private func screen(_ point: CGPoint, size: CGSize) -> CGPoint {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        return CGPoint(x: center.x + (point.x - center.x) * zoom + offset.width,
                       y: center.y + (point.y - center.y) * zoom + offset.height)
    }

    private func screenRect(_ rect: CGRect, size: CGSize) -> CGRect {
        let a = screen(CGPoint(x: rect.minX, y: rect.minY), size: size)
        let b = screen(CGPoint(x: rect.maxX, y: rect.maxY), size: size)
        return CGRect(x: a.x, y: a.y, width: b.x - a.x, height: b.y - a.y)
    }

    private func drawBackdrop(in context: inout GraphicsContext, layout: SenseMapLayout, size: CGSize) {
        let field = screenRect(layout.fieldRect, size: size)
        let band = screenRect(layout.bandRect, size: size)

        // Axes through the middle of the field.
        var axes = Path()
        axes.move(to: CGPoint(x: field.midX, y: field.minY))
        axes.addLine(to: CGPoint(x: field.midX, y: field.maxY))
        axes.move(to: CGPoint(x: field.minX, y: field.midY))
        axes.addLine(to: CGPoint(x: field.maxX, y: field.midY))
        context.stroke(axes, with: .color(Paper.rule), style: StrokeStyle(lineWidth: 1, dash: [3, 5]))

        // The band for feelings and everything else.
        let bandShape = RoundedRectangle(cornerRadius: 14 * min(zoom, 2)).path(in: band)
        context.fill(bandShape, with: .color(Paper.rule.opacity(0.28)))

        let label = MatopeFont.monoFixed(9, bold: true)
        func draw(_ text: LocalizedStringKey, at point: CGPoint, anchor: UnitPoint) {
            context.draw(Text(text).font(label).tracking(2).foregroundColor(Paper.muted), at: point, anchor: anchor)
        }
        draw("SOUND · 音", at: CGPoint(x: field.midX, y: field.minY - 14), anchor: .center)
        draw("MANNER · 様子", at: CGPoint(x: field.midX, y: field.maxY + 12), anchor: .center)
        draw("← SOFT · やわらか", at: CGPoint(x: field.minX, y: field.midY - 10), anchor: .leading)
        draw("かたい · HARD →", at: CGPoint(x: field.maxX, y: field.midY - 10), anchor: .trailing)
        draw("FEELINGS & OTHER · 気持ち・その他", at: CGPoint(x: band.minX + 12, y: band.minY + 12), anchor: .leading)
    }

    private func drawDots(in context: inout GraphicsContext, layout: SenseMapLayout, size: CGSize, now: Date) {
        let visible = CGRect(origin: .zero, size: size).insetBy(dx: -30, dy: -30)
        let radius = 4.5 * sqrt(zoom)
        let showLabels = zoom >= Self.labelZoom
        let bloomProgress: Double? = bloomStart.map { min(now.timeIntervalSince($0) / Self.bloomLength, 1) }

        // Words still to come first, so open words sit on top.
        for entry in entries where entry.state == .upcoming {
            let p = screen(layout.position(of: entry.point), size: size)
            guard visible.contains(p) else { continue }
            let r = 1.4 * sqrt(zoom)
            context.fill(Circle().path(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                         with: .color(Paper.muted.opacity(0.28)))
        }
        for entry in entries where entry.state != .upcoming {
            guard let item = entry.item else { continue }
            let p = screen(layout.position(of: entry.point), size: size)
            guard visible.contains(p) else { continue }
            let rect = CGRect(x: p.x - radius, y: p.y - radius, width: radius * 2, height: radius * 2)

            if entry.state == .lit {
                var r = rect
                if let progress = bloomProgress, bloomIDs.contains(entry.id), !reduceMotion {
                    // Grows in from nothing with a ring that spreads and fades.
                    let grow = min(progress / 0.45, 1)
                    r = rect.insetBy(dx: radius * (1 - grow), dy: radius * (1 - grow))
                    let ring = radius * (1 + progress * 3.5)
                    context.stroke(Circle().path(in: CGRect(x: p.x - ring, y: p.y - ring, width: ring * 2, height: ring * 2)),
                                   with: .color(item.background.opacity(1 - progress)), lineWidth: 1.5)
                }
                context.fill(Circle().path(in: r), with: .color(item.background))
                context.stroke(Circle().path(in: r), with: .color(item.primaryText.opacity(0.85)), lineWidth: 1)
                if showLabels {
                    context.draw(Text(item.japanese)
                                    .font(MatopeFont.display(item.typeface, size: 11))
                                    .foregroundColor(Paper.ink),
                                 at: CGPoint(x: p.x + radius + 4, y: p.y), anchor: .leading)
                }
            } else {
                let r = rect.insetBy(dx: radius * 0.2, dy: radius * 0.2)
                context.stroke(Circle().path(in: r), with: .color(Paper.muted.opacity(0.7)), lineWidth: 1)
            }

            if entry.id == selectedID {
                let ring = radius + 5
                context.stroke(Circle().path(in: CGRect(x: p.x - ring, y: p.y - ring, width: ring * 2, height: ring * 2)),
                               with: .color(Paper.ink), lineWidth: 1.5)
            }
        }
    }

    // MARK: The name card

    private var selectedEntry: Entry? {
        selectedID.flatMap { id in entries.first { $0.id == id } }
    }

    private func callout(entry: Entry, item: Onomatopoeia, at point: CGPoint, size: CGSize) -> some View {
        let locked = entry.state == .locked
        let below = point.y < 90
        let width: CGFloat = 190
        let x = min(max(point.x, width / 2 + 8), size.width - width / 2 - 8)
        let y = below ? point.y + 58 : point.y - 58

        return Button {
            open(entry)
        } label: {
            VStack(spacing: 3) {
                Text(item.japanese)
                    .font(MatopeFont.display(item.typeface, size: 24))
                    .foregroundStyle(item.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(item.romaji)
                    .font(MatopeFont.monoFixed(9))
                    .tracking(2)
                    .foregroundStyle(item.secondaryText)
                    .lineLimit(1)
                Text(locked ? String(localized: "LOCKED") : item.primaryTranslation)
                    .font(locked ? MatopeFont.monoFixed(9, bold: true) : MatopeFont.serif(14, italic: true))
                    .tracking(locked ? 2 : 0)
                    .foregroundStyle(item.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(width: width)
            .background(item.background, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(item.primaryText.opacity(0.18), lineWidth: 1))
            .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
        }
        .buttonStyle(PressableTileStyle())
        .position(x: x, y: y)
        .transition(.scale(scale: 0.85).combined(with: .opacity))
        .id(entry.id)
        .accessibilityHint(locked ? "Opens the store" : "Opens the word")
    }

    // MARK: Gestures

    private func magnify(size: CGSize) -> some Gesture {
        MagnifyGesture()
            .onChanged { value in
                zoom = min(max(zoomAtGestureStart * value.magnification, Self.minZoom), Self.maxZoom)
                offset = clamped(offset, size: size)
            }
            .onEnded { _ in
                zoomAtGestureStart = zoom
                offsetAtGestureStart = offset
            }
    }

    private func pan(size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { value in
                offset = clamped(CGSize(width: offsetAtGestureStart.width + value.translation.width,
                                        height: offsetAtGestureStart.height + value.translation.height), size: size)
            }
            .onEnded { _ in offsetAtGestureStart = offset }
    }

    /// Keeps the map on screen: at zoom 1 it can't move; zoomed in, it pans up to its edges.
    private func clamped(_ value: CGSize, size: CGSize) -> CGSize {
        let maxX = size.width * (zoom - 1) / 2
        let maxY = size.height * (zoom - 1) / 2
        return CGSize(width: min(max(value.width, -maxX), maxX), height: min(max(value.height, -maxY), maxY))
    }

    private func setZoom(_ value: CGFloat) {
        withAnimation(.easeInOut(duration: 0.3)) {
            let ratio = min(max(value, Self.minZoom), Self.maxZoom) / zoom
            zoom *= ratio
            offset = CGSize(width: offset.width * ratio, height: offset.height * ratio)
            if zoom <= Self.minZoom { offset = .zero }
            zoomAtGestureStart = zoom
            offsetAtGestureStart = offset
        }
    }

    private func tapped(at location: CGPoint, layout: SenseMapLayout, size: CGSize) {
        var best: (entry: Entry, distance: CGFloat)?
        for entry in entries where entry.state != .upcoming {
            let p = screen(layout.position(of: entry.point), size: size)
            let distance = hypot(p.x - location.x, p.y - location.y)
            if distance < 24, distance < (best?.distance ?? .infinity) { best = (entry, distance) }
        }
        guard let hit = best?.entry, let item = hit.item else {
            withAnimation(.easeOut(duration: 0.2)) { selectedID = nil }
            return
        }
        if hit.id == selectedID {
            open(hit)
            return
        }
        withAnimation(.spring(duration: 0.3)) { selectedID = hit.id }
        if hit.state == .lit && model.playsWordHaptics {
            model.feel(item)
        } else {
            selectionTick += 1
        }
    }

    /// Opens the word in the viewer, or the store for a locked word.
    private func open(_ entry: Entry) {
        guard let item = entry.item else { return }
        if entry.state == .lit {
            model.open(item)
        } else {
            model.unlockFocusID = item.id
            model.ensureAdsPrepared()
            showPaywall = true
        }
    }

    // MARK: Data

    /// Rebuilds the dots from the current unlock state; words lit since the last
    /// visit bloom (not on the very first visit, when everything would).
    private func refresh(bloom: Bool) {
        let items = model.library.items(in: .main)
        let present = Set(items.map(\.id))
        var built = items.map { item in
            Entry(id: item.id, item: item, point: model.senseMap.point(for: item.id),
                  state: model.isUnlocked(item) ? .lit : .locked)
        }
        built += model.senseMap.upcomingIDs(excluding: present).map { id in
            Entry(id: id, item: nil, point: model.senseMap.point(for: id), state: .upcoming)
        }
        entries = built

        let lit = Set(built.filter { $0.state == .lit }.map(\.id))
        if bloom && model.store.hasOpenedSenseMap {
            let fresh = lit.subtracting(model.store.senseMapLitIDs)
            if !fresh.isEmpty {
                bloomIDs = fresh
                bloomStart = Date()
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: UInt64(Self.bloomLength * 1_000_000_000))
                    bloomStart = nil
                }
            }
        }
        model.store.recordSenseMapLit(lit)
    }
}
