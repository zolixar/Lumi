import SwiftUI

struct PresetEditor: View {
    @State var preset: Preset
    var isNew: Bool
    @Environment(\.dismiss) private var dismiss

    private var trimmedName: String { preset.name.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ModeTile(
                        name: trimmedName.isEmpty ? "New mode" : trimmedName,
                        symbol: preset.symbol,
                        sample: LookSample(preset.look, ledCount: 7),
                        isOn: false,
                        cornerRadius: DS.Radius.card
                    )
                    .frame(height: 132)

                    TextField("Mode name", text: $preset.name)
                        .font(DS.Font.rowLabel(15.5))
                        .foregroundStyle(DS.Colors.ink)
                        .textInputAutocapitalization(.words)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 13)
                        .topLitCard(radius: DS.Radius.action)

                    VStack(alignment: .leading, spacing: 10) {
                        DSEyebrow(title: "Icon")
                        symbols
                    }
                    .panel()

                    LookPicker(look: $preset.look)
                    TryButton(look: preset.look)
                }
                .padding(20)
            }
            .background(DS.Colors.ground.ignoresSafeArea())
            .navigationTitle(isNew ? "New mode" : "Edit mode")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        preset.name = trimmedName
                        let light = StripController.shared.light
                        let old = PresetStore.shared.presets.first { $0.id == preset.id }
                        PresetStore.shared.save(preset)
                        // If this mode is on now, show the change on the strip too.
                        if let old, light.isOn, old.look.matches(light.look), !MacLink.shared.isMovieOn {
                            Lights.apply(preset.look)
                        }
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(trimmedName.isEmpty)
                }
            }
        }
    }

    private var symbols: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 7), count: 8), spacing: 7) {
            ForEach(Preset.symbols, id: \.self) { symbol in
                let isSelected = preset.symbol == symbol
                Button {
                    withAnimation(DS.Motion.standard) { preset.symbol = symbol }
                } label: {
                    Image(systemName: symbol)
                        .font(.system(size: 15, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .foregroundStyle(isSelected ? Color.white : DS.Colors.ink)
                        .background(
                            isSelected ? DS.Colors.green : DS.Colors.well,
                            in: RoundedRectangle(cornerRadius: DS.Radius.iconTile, style: .continuous)
                        )
                }
                .buttonStyle(PressStyle())
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}
