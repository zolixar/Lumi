import SwiftUI

struct PresetEditor: View {
    @State var preset: Preset
    var isNew: Bool
    @Environment(\.dismiss) private var dismiss

    private var trimmedName: String { preset.name.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    ModeTile(name: trimmedName.isEmpty ? "New mode" : trimmedName, symbol: preset.symbol,
                             sample: LookSample(preset.look, ledCount: 7), isOn: false)
                        .frame(height: 132)
                    TextField("Name", text: $preset.name)
                        .textInputAutocapitalization(.words)
                        .padding(14)
                        .background(Color.panel, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(Color.panelStroke, lineWidth: 1)
                        }
                    symbols
                    LookPicker(look: $preset.look)
                    TryButton(look: preset.look)
                }
                .padding(20)
            }
            .background(Color.skirting)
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
                    .disabled(trimmedName.isEmpty)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var symbols: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 8), spacing: 6) {
            ForEach(Preset.symbols, id: \.self) { symbol in
                Button { preset.symbol = symbol } label: {
                    Image(systemName: symbol)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .foregroundStyle(preset.symbol == symbol ? Color.skirting : .white)
                        .background(preset.symbol == symbol ? Color.accent : Color.panel.opacity(0.6),
                                    in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(preset.symbol == symbol ? .isSelected : [])
            }
        }
    }
}
