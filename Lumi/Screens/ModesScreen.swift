import SwiftUI

struct ModesScreen: View {
    @State private var store = PresetStore.shared
    @State private var editing: Preset?
    @State private var creating: Preset?
    @State private var draggingID: UUID?

    var body: some View {
        RoomScreen(title: "Modes") {
            DSCircleIconButton(systemName: "plus", accessibilityLabel: "New mode") {
                creating = Preset(name: "", symbol: Preset.symbols[0], look: StripController.shared.light.look)
            }
        } content: {
            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible())], spacing: 14) {
                    Section {
                        ForEach(Array(store.presets.enumerated()), id: \.element.id) { index, preset in
                            PresetTile(preset: preset, trailingSpace: 38, showWidgetBadge: index < 4)
                                .frame(height: 126)
                                .opacity(draggingID == preset.id ? 0.55 : 1)
                                .overlay(alignment: .bottomTrailing) {
                                    Button { editing = preset } label: {
                                        // Section 5.3D Frosted Media Pill over dark showcase tile
                                        Image(systemName: "paintpalette.fill")
                                            .font(.system(size: 13.5, weight: .semibold))
                                            .foregroundStyle(.white)
                                            .frame(width: 34, height: 34)
                                            .background(Color(hex: 0x424245, opacity: 0.76), in: Circle())
                                            .overlay {
                                                Circle().strokeBorder(Color(hex: 0xE8E8ED, opacity: 0.16), lineWidth: 1)
                                            }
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
                                    withAnimation(DS.Motion.card) {
                                        store.move(from: sourceID, to: preset.id)
                                    }
                                    return true
                                } isTargeted: { _ in }
                                .contextMenu {
                                    Button("Edit", systemImage: "slider.horizontal.3") { editing = preset }
                                    Button("Duplicate", systemImage: "plus.square.on.square") {
                                        withAnimation(DS.Motion.card) { store.duplicate(preset) }
                                    }
                                    if index > 0 {
                                        Button("Move earlier", systemImage: "arrow.up.left") {
                                            withAnimation(DS.Motion.card) { store.move(preset, offset: -1) }
                                        }
                                    }
                                    if index < store.presets.count - 1 {
                                        Button("Move later", systemImage: "arrow.down.right") {
                                            withAnimation(DS.Motion.card) { store.move(preset, offset: 1) }
                                        }
                                    }
                                    Divider()
                                    Button("Delete", systemImage: "trash", role: .destructive) {
                                        withAnimation(DS.Motion.card) { store.delete(preset) }
                                    }
                                }
                        }
                    } header: {
                        MovieTile(ledCount: 7, cornerRadius: DS.Radius.card)
                            .frame(height: 138)
                            .padding(.bottom, 2)
                    } footer: {
                        Text("Drag modes to reorder — the first four appear in the Remote widget. Tap the palette to edit, or touch and hold for more actions.")
                            .font(.footnote)
                            .foregroundStyle(DS.Colors.inkFaint)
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
    var cornerRadius: CGFloat = DS.Radius.well
    @State private var strip = StripController.shared

    var body: some View {
        Button { Lights.apply(preset.look) } label: {
            ModeTile(
                name: preset.name,
                symbol: preset.symbol,
                sample: LookSample(preset.look),
                isOn: isOn,
                trailingSpace: trailingSpace,
                cornerRadius: cornerRadius
            )
            .overlay(alignment: .topTrailing) {
                if showWidgetBadge {
                    Image(systemName: "square.grid.2x2.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.82))
                        .padding(5.5)
                        .background(Color(hex: 0x151517, opacity: 0.65), in: Circle())
                        .overlay(Circle().strokeBorder(.white.opacity(0.14), lineWidth: 0.75))
                        .padding(.top, 28)
                        .padding(.trailing, 9)
                }
            }
            .overlay {
                if !Lights.canChange {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(Color(hex: 0x151517, opacity: 0.44))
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
    var cornerRadius: CGFloat = DS.Radius.well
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
                cornerRadius: cornerRadius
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
