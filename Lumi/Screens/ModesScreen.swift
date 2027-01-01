import SwiftUI

struct ModesScreen: View {
    @State private var store = PresetStore.shared
    @State private var editing: Preset?
    /// The tile another one is being held over. The system clears it whenever a drag leaves or ends.
    @State private var dropTarget: UUID?
    @Environment(Router.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .headline) private var tileHeight: CGFloat = 132

    private var move: Animation? { reduceMotion ? nil : DS.Motion.slide }

    var body: some View {
        RoomScreen(title: "Modes") {
            ScrollView {
                VStack(spacing: 14) {
                    MovieTile(ledCount: 7).frame(height: tileHeight)
                    if store.presets.isEmpty { empty } else { grid }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
            }
            .clearsDock()
        }
        .sheet(item: $editing) { PresetEditor(preset: $0, isNew: false) }
    }

    private var grid: some View {
        VStack(alignment: .leading, spacing: 14) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: typeSize.isAccessibilitySize ? 1 : 2), spacing: 14) {
                ForEach(Array(store.presets.enumerated()), id: \.element.id) { index, preset in
                    PresetTile(preset: preset, isInWidget: index < 4)
                        .frame(height: tileHeight)
                        .overlay(alignment: .topTrailing) {
                            // The tile of the mode that is on draws back inside a ring, and the button moves in with it.
                            menu(preset, at: index)
                                .padding(Lights.isOn(preset) ? ChosenRing.gap : 0)
                                .motion(DS.Motion.press, value: Lights.isOn(preset))
                        }
                        .overlay {
                            RoundedRectangle(cornerRadius: DS.Radius.media, style: .continuous)
                                .strokeBorder(DS.Colors.signal, style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
                                .opacity(dropTarget == preset.id ? 1 : 0)
                        }
                        .draggable(preset.id.uuidString) {
                            PresetTile(preset: preset).frame(width: 150, height: 100)
                        }
                        .dropDestination(for: String.self) { items, _ in
                            guard let source = items.first.flatMap(UUID.init) else { return false }
                            withAnimation(move) { store.move(from: source, to: preset.id) }
                            return true
                        } isTargeted: { isOver in
                            if isOver { dropTarget = preset.id } else if dropTarget == preset.id { dropTarget = nil }
                        }
                        .contextMenu { actions(preset, at: index) }
                }
            }
            Text("Drag modes to reorder them. The first four appear in the Remote widget.")
                .textRole(.caption)
                .foregroundStyle(DS.Colors.inkMuted)
                .padding(.horizontal, 4)
        }
    }

    private func menu(_ preset: Preset, at index: Int) -> some View {
        Menu { actions(preset, at: index) } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(DS.Colors.ink)
                .frame(width: 28, height: 28)
                .background(DS.Colors.night.opacity(0.72), in: Circle())
                .onLitWall()
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        // Below the strip, which runs along the top of the picture.
        .padding(.top, 18)
        .padding(.trailing, 2)
        .accessibilityLabel("Change \(preset.name)")
    }

    @ViewBuilder private func actions(_ preset: Preset, at index: Int) -> some View {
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

    private var empty: some View {
        VStack(spacing: 14) {
            Image(systemName: "square.grid.2x2")
                .font(.system(size: 24, weight: .medium))
                .foregroundStyle(DS.Colors.inkMuted)
                .accessibilityHidden(true)
            VStack(spacing: 4) {
                Text("No modes yet")
                    .textRole(.heading)
                    .foregroundStyle(DS.Colors.ink)
                Text("A mode keeps a light you like, with its colour, brightness and speed.")
                    .textRole(.secondary)
                    .foregroundStyle(DS.Colors.inkMuted)
                    .multilineTextAlignment(.center)
            }
            VStack(spacing: 10) {
                Button("Create mode") { router.createMode() }
                    .buttonStyle(PrimaryButtonStyle(fillsWidth: true))
                Button("Restore defaults") { withAnimation(move) { store.restoreBuiltIns() } }
                    .buttonStyle(SecondaryButtonStyle(fillsWidth: true))
            }
        }
        .padding(24)
        .paperCard()
    }
}

struct PresetTile: View {
    var preset: Preset
    var isInWidget = false

    var body: some View {
        Button { Lights.apply(preset.look) } label: {
            ModeTile(name: preset.name, symbol: preset.symbol, sample: LookSample(preset.look), isOn: isOn,
                     cue: preset.look.cue, isInWidget: isInWidget)
                .overlay {
                    if !Lights.canChange {
                        RoundedRectangle(cornerRadius: DS.Radius.media, style: .continuous)
                            .fill(DS.Wall.shade.opacity(0.4))
                    }
                }
        }
        .buttonStyle(PressStyle())
        .disabled(!Lights.canChange)
        .saturation(Lights.canChange ? 1 : 0.45)
        .sensoryFeedback(.impact, trigger: isOn) { _, new in new }
    }

    private var isOn: Bool { Lights.isOn(preset) }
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
                isOn: mac.isMovieOn,
                cue: "Follows your Mac"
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
