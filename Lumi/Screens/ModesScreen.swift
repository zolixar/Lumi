import SwiftUI

struct ModesScreen: View {
    @State private var store = PresetStore.shared
    @State private var editing: Preset?
    @State private var creating: Preset?
    @State private var draggingID: UUID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .headline) private var tileHeight: CGFloat = 126

    private var move: Animation? { reduceMotion ? nil : DS.Motion.slide }

    var body: some View {
        RoomScreen(title: "Modes") {
            CircleIconButton(systemName: "plus", accessibilityLabel: "New mode") {
                creating = Preset(name: "", symbol: Preset.symbols[0], look: StripController.shared.light.look)
            }
        } content: {
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: typeSize.isAccessibilitySize ? 1 : 2), spacing: 14) {
                    Section {
                        ForEach(Array(store.presets.enumerated()), id: \.element.id) { index, preset in
                            PresetTile(preset: preset, trailingSpace: 38, showWidgetBadge: index < 4)
                                .frame(height: tileHeight)
                                .opacity(draggingID == preset.id ? 0.55 : 1)
                                .overlay(alignment: .bottomTrailing) {
                                    Button { editing = preset } label: {
                                        Image(systemName: "paintpalette.fill")
                                            .font(.system(size: 14, weight: .medium))
                                            .foregroundStyle(DS.Colors.ink)
                                            .frame(width: 34, height: 34)
                                            .glass(in: Circle(), interactive: true)
                                            .onLitWall()
                                            .frame(width: 48, height: 48)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(PressStyle())
                                    .accessibilityLabel("Change \(preset.name)")
                                }
                                .draggable(preset.id.uuidString) {
                                    PresetTile(preset: preset)
                                        .frame(width: 150, height: 100)
                                        .onAppear { draggingID = preset.id }
                                }
                                .dropDestination(for: String.self) { items, _ in
                                    defer { draggingID = nil }
                                    guard let idString = items.first, let sourceID = UUID(uuidString: idString) else { return false }
                                    withAnimation(move) {
                                        store.move(from: sourceID, to: preset.id)
                                    }
                                    return true
                                } isTargeted: { _ in }
                                .contextMenu {
                                    Button("Edit", systemImage: "slider.horizontal.3") { editing = preset }
                                    Button("Duplicate", systemImage: "plus.square.on.square") {
                                        withAnimation(move) { store.duplicate(preset) }
                                    }
                                    if index > 0 {
                                        Button("Move earlier", systemImage: "arrow.up.left") {
                                            withAnimation(move) { store.move(preset, offset: -1) }
                                        }
                                    }
                                    if index < store.presets.count - 1 {
                                        Button("Move later", systemImage: "arrow.down.right") {
                                            withAnimation(move) { store.move(preset, offset: 1) }
                                        }
                                    }
                                    Divider()
                                    Button("Delete", systemImage: "trash", role: .destructive) {
                                        withAnimation(move) { store.delete(preset) }
                                    }
                                }
                        }
                    } header: {
                        MovieTile(ledCount: 7)
                            .frame(height: tileHeight + 12)
                            .padding(.bottom, 2)
                    } footer: {
                        Text("Drag modes to reorder — the first four appear in the Remote widget. Tap the palette to edit, or touch and hold for more actions.")
                            .textRole(.caption)
                            .foregroundStyle(DS.Colors.inkMuted)
                            .padding(.top, 6)
                    }
                }
                .padding(20)
            }
        }
        .sheet(item: $editing) { PresetEditor(preset: $0, isNew: false) }
        .sheet(item: $creating) { PresetEditor(preset: $0, isNew: true) }
    }
}

struct PresetTile: View {
    var preset: Preset
    var trailingSpace: CGFloat = 0
    var showWidgetBadge: Bool = false
    @State private var strip = StripController.shared

    var body: some View {
        Button { Lights.apply(preset.look) } label: {
            ModeTile(
                name: preset.name,
                symbol: preset.symbol,
                sample: LookSample(preset.look),
                isOn: isOn,
                trailingSpace: trailingSpace
            )
            .overlay(alignment: .topTrailing) {
                if showWidgetBadge {
                    Image(systemName: "square.grid.2x2.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(DS.Colors.ink)
                        .padding(6)
                        .background(DS.Colors.paper.opacity(0.78), in: Circle())
                        .onLitWall()
                        .padding(.top, 28)
                        .padding(.trailing, 9)
                }
            }
            .overlay {
                if !Lights.canChange {
                    RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous)
                        .fill(DS.Wall.shade.opacity(0.4))
                }
            }
        }
        .buttonStyle(PressStyle())
        .disabled(!Lights.canChange)
        .saturation(Lights.canChange ? 1 : 0.45)
        .sensoryFeedback(.impact, trigger: isOn) { _, new in new }
    }

    private var isOn: Bool {
        (strip.link == .connected || Lights.isRelayingViaMac) && strip.light.isOn && preset.look.matches(strip.light.look)
    }
}

/// Movie mode runs on the Mac, so it works even when this iPhone doesn't have the strip.
struct MovieTile: View {
    var ledCount: Int
    @State private var mac = MacLink.shared

    private static let picture = [RGB(40, 90, 255), RGB(0, 190, 220), RGB(255, 120, 40), RGB(230, 30, 90)]

    var body: some View {
        Button {
            mac.attempt { if mac.isMovieOn { try await mac.stopMovie() } else { try await mac.startMovie(patient: true) } }
        } label: {
            ModeTile(
                name: label,
                symbol: mac.isAudioReactive ? "waveform" : "tv.fill",
                sample: LookSample(colours: Self.picture, ledCount: ledCount),
                isOn: mac.isMovieOn
            )
        }
        .buttonStyle(PressStyle())
        .disabled(mac.isWorking)
    }

    private var label: String {
        guard mac.isWorking else { return mac.isAudioReactive && mac.isMovieOn ? "Movie + Music" : "Movie mode" }
        return mac.isWaitingForApproval ? "Allow on your Mac" : mac.isMovieOn ? "Ending" : "Starting"
    }
}
