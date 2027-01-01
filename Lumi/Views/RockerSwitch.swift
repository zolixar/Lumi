import SwiftUI

/// The wall switch, drawn in flat greys, with a small light while it is on. It hangs on the lit wall, so it is dark in both themes.
struct RockerSwitch: View {
    @Binding var isOn: Bool

    var body: some View {
        Button { isOn.toggle() } label: {
            VStack(spacing: 0) {
                half(isPressedIn: isOn) {
                    VStack(spacing: 8) {
                        Circle()
                            .fill(isOn ? DS.Colors.sigRecovery : DS.Colors.control)
                            .frame(width: 5, height: 5)
                            .shadow(color: DS.Colors.sigRecovery.opacity(isOn ? 0.8 : 0), radius: 3)
                        Capsule().frame(width: 2.8, height: 12)
                    }
                }
                half(isPressedIn: !isOn) {
                    Circle().strokeBorder(lineWidth: 2.5).frame(width: 13, height: 13)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.media - 8, style: .continuous))
            .padding(10)
            .background {
                RoundedRectangle(cornerRadius: DS.Radius.media, style: .continuous)
                    .fill(DS.Colors.paper)
                    .strokeBorder(DS.Colors.edge)
            }
            .frame(width: 82, height: 126)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .motion(DS.Motion.press, value: isOn)
        .sensoryFeedback(.impact(weight: .heavy), trigger: isOn)
        .accessibilityRepresentation { Toggle("Lights", isOn: $isOn).toggleStyle(.switch) }
    }

    /// The half that is pushed in lies in shade.
    private func half(isPressedIn: Bool, @ViewBuilder mark: () -> some View) -> some View {
        Rectangle()
            .fill(isPressedIn ? DS.Colors.canvasApp : DS.Colors.mat)
            .overlay { mark().foregroundStyle(isPressedIn ? DS.Colors.ink : DS.Colors.inkMuted) }
    }
}
