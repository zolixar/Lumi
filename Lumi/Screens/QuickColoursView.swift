import SwiftUI

/// Lets the user choose, reorder, add, or remove the Quick Colours shown on the Home screen.
struct QuickColoursView: View {
    @State private var store = QuickColourStore.shared
    @State private var selectedIndex = 0
    @State private var previewOnStrip = false

    @Environment(\.self) private var environment

    private var safeIndex: Int {
        min(max(selectedIndex, 0), max(store.colours.count - 1, 0))
    }

    private var activeColour: RGB {
        store.colours.indices.contains(safeIndex) ? store.colours[safeIndex] : Swatch.white.rgb
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                previewCard
                editorCards

                Button("Reset to default colours", role: .destructive) {
                    store.resetToDefaults()
                    selectedIndex = min(safeIndex, store.colours.count - 1)
                    publishChanges()
                }
                .buttonStyle(SecondaryButtonStyle(fillsWidth: true, isDestructive: true))
                .disabled(store.isDefault)
            }
            .padding(20)
        }
        .onAppCanvas()
        .navigationTitle("Quick colours")
        .navigationBarTitleDisplayMode(.inline)
        .doneButton()
        .onDisappear {
            publishChanges()
            Task { await MacLink.shared.syncConfigQuietly() }
        }
    }

    // MARK: Home Bar Preview & Slot Controls

    private var previewCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                GroupLabel(title: "Home screen bar")
                Spacer()
                Text("\(store.colours.count) of \(QuickColourStore.maxCount)")
                    .textRole(.caption)
                    .monospacedDigit()
                    .foregroundStyle(DS.Colors.inkMuted)
            }

            HStack(spacing: 7) {
                ForEach(Array(store.colours.enumerated()), id: \.offset) { index, rgb in
                    Button {
                        selectedIndex = index
                        if previewOnStrip && Lights.canChange {
                            Lights.setColour(rgb, animated: false)
                        }
                    } label: {
                        LEDChip(colour: rgb.color, isSelected: index == safeIndex)
                            .aspectRatio(1, contentMode: .fit)
                            .frame(maxWidth: 44, maxHeight: 44)
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle().inset(by: -5))
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel("Slot \(index + 1), \(Swatch.name(for: rgb))")
                    .accessibilityAddTraits(index == safeIndex ? .isSelected : [])
                }

                Image(systemName: "ellipsis")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(DS.Colors.inkMuted)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(DS.Colors.tint, in: Circle())
                    .aspectRatio(1, contentMode: .fit)
                    .frame(maxWidth: 44, maxHeight: 44)
                    .frame(maxWidth: .infinity)
                    .opacity(0.6)
                    .accessibilityHidden(true)
            }
            .fixedSize(horizontal: false, vertical: true)

            Rectangle().fill(DS.Colors.hairline).frame(height: 0.5)

            HStack(spacing: 10) {
                LightDot(colour: activeColour.color, size: 16)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Slot \(safeIndex + 1) · \(Swatch.name(for: activeColour))")
                        .textRole(.row)
                        .foregroundStyle(DS.Colors.ink)
                        .lineLimit(1)
                    Text(activeColour.hexString)
                        .font(.system(.footnote, design: .monospaced))
                        .foregroundStyle(DS.Colors.inkMuted)
                }
                Spacer(minLength: 4)
            }

            HStack(spacing: 8) {
                Button {
                    selectedIndex = store.move(index: safeIndex, offset: -1)
                    publishChanges()
                } label: {
                    Image(systemName: "chevron.left")
                }
                .buttonStyle(SecondaryButtonStyle(size: .compact))
                .disabled(safeIndex == 0)
                .accessibilityLabel("Move slot left")

                Button {
                    selectedIndex = store.move(index: safeIndex, offset: 1)
                    publishChanges()
                } label: {
                    Image(systemName: "chevron.right")
                }
                .buttonStyle(SecondaryButtonStyle(size: .compact))
                .disabled(safeIndex >= store.colours.count - 1)
                .accessibilityLabel("Move slot right")

                Spacer(minLength: 4)

                if store.canRemove {
                    Button {
                        selectedIndex = store.remove(at: safeIndex)
                        publishChanges()
                    } label: {
                        Label("Remove", systemImage: "minus")
                    }
                    .buttonStyle(SecondaryButtonStyle(size: .compact, isDestructive: true))
                }

                if store.canAdd {
                    Button {
                        let next = store.suggestedNextColour()
                        if let added = store.append(next) {
                            selectedIndex = added
                            publishChanges()
                            if previewOnStrip && Lights.canChange {
                                Lights.setColour(next, animated: false)
                            }
                        }
                    } label: {
                        Label("Add", systemImage: "plus")
                    }
                    .buttonStyle(SecondaryButtonStyle(size: .compact))
                }
            }

            if Lights.canChange {
                Rectangle().fill(DS.Colors.hairline).frame(height: 0.5)
                Toggle(isOn: $previewOnStrip) {
                    HStack(spacing: 10) {
                        RowIcon(systemName: "light.strip.2")
                        Text("Preview on strip while picking")
                            .textRole(.secondary, weight: .medium)
                            .foregroundStyle(DS.Colors.ink)
                    }
                }
                .onChange(of: previewOnStrip) { _, enabled in
                    if enabled && Lights.canChange {
                        Lights.setColour(activeColour, animated: false)
                    }
                }
            }
        }
        .panel()
    }

    // MARK: Colour Pickers for Active Slot

    private var editorCards: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 12) {
                GroupLabel(title: "Palette")
                ColourGrid(selection: activeColour) { colour in
                    pick(colour)
                }
            }
            .panel()

            KelvinSlider(colour: activeColour) { rgb in
                pick(rgb)
            }
            .panel()

            ExactColourRow(colour: activeColour.color) { pick(RGB($0, in: environment)) }
        }
    }

    // MARK: Actions

    private func pick(_ colour: RGB) {
        // `WidgetBridge` follows the store and waits for a drag to settle. Widgets may only reload so often in a day.
        store.set(colour, at: safeIndex)
        if previewOnStrip && Lights.canChange {
            Lights.setColour(colour, animated: false)
        }
    }

    private func publishChanges() {
        WidgetBridge.publish()
    }
}
