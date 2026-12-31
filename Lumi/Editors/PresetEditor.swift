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
                        cue: preset.look.cue
                    )
                    .frame(height: 132)

                    TextField("Mode name", text: $preset.name)
                        .textRole(.body)
                        .textInputAutocapitalization(.words)
                        .field()

                    VStack(alignment: .leading, spacing: 10) {
                        GroupLabel(title: "Icon")
                        symbols
                    }
                    .panel()

                    LookPicker(look: $preset.look)
                    TryButton(look: preset.look)
                }
                .padding(20)
            }
            .onAppCanvas()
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
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
            ForEach(Preset.symbols, id: \.self) { symbol in
                let isSelected = preset.symbol == symbol
                Button {
                    preset.symbol = symbol
                } label: {
                    Image(systemName: symbol)
                        .font(.system(size: 16, weight: .medium))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(isSelected ? DS.Colors.onSignal : DS.Colors.ink)
                        .background(isSelected ? DS.Colors.signal : DS.Colors.tint, in: Circle())
                }
                .buttonStyle(PressStyle())
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}
