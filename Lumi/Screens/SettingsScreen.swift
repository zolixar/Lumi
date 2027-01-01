import SwiftUI
import UniformTypeIdentifiers

/// Opened from the gear at the top of every screen. Its pages open inside the same sheet.
struct SettingsScreen: View {
    private enum Page: Hashable { case strips, calibration, quickColours, location, siri, stripLab }

    @State private var strip = StripController.shared
    @State private var mac = MacLink.shared
    @State private var presets = PresetStore.shared
    @State private var quickColours = QuickColourStore.shared
    @AppStorage("appearanceMode") private var appearanceMode = AppearanceMode.standard
    @AppStorage(Lights.showFollowSunKey) private var showFollowSun = true

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var path: [Page] = []
    /// It lives in the user defaults, so it is read again after coming back from its page.
    @State private var solarLocationName = SolarLocation.load()?.name
    @State private var showsImporter = false
    @State private var backupMessage: String?

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    stripSection
                    appearanceSection
                    macSection
                    sunSection
                    backupSection
                    settingsSection("Diagnostics") {
                        navRow(title: "Strip Lab & packet log", icon: "wrench.and.screwdriver.fill", page: .stripLab)
                    }

                    HStack(spacing: 6) {
                        Text("lumi").fontWeight(.semibold)
                        Text(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                            .monospacedDigit()
                    }
                    .textRole(.caption)
                    .foregroundStyle(DS.Colors.inkMuted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                .padding(20)
            }
            .onAppCanvas()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .doneButton()
            .navigationDestination(for: Page.self) { page in
                Group {
                    switch page {
                    case .strips: StripPickerView()
                    case .calibration: CalibrationView()
                    case .quickColours: QuickColoursView()
                    case .location: LocationSettingsView()
                    case .siri: SiriHelpView()
                    case .stripLab: StripLabView()
                    }
                }
                .environment(\.isPushed, true)
            }
        }
        .tint(DS.Colors.signal)
        .onAppear {
            strip.readRSSI()
            solarLocationName = SolarLocation.load()?.name
        }
        .onChange(of: path) { solarLocationName = SolarLocation.load()?.name }
        .macProblemAlert()
        .fileImporter(isPresented: $showsImporter, allowedContentTypes: [.json]) { result in
            do {
                let url = try result.get()
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                let data = try Data(contentsOf: url)
                let backup = try LumiBackup.decode(data)
                backup.restore()
                backupMessage = "Restored \(backup.presets.count) modes and \(backup.automations.count) automations."
            } catch {
                backupMessage = "Couldn’t import that backup file."
            }
        }
        .alert("Backup", isPresented: Binding(get: { backupMessage != nil }, set: { if !$0 { backupMessage = nil } })) {
            Button("OK") {}
        } message: {
            Text(backupMessage ?? "")
        }
    }

    // MARK: Strip

    private var stripSection: some View {
        settingsSection("Strip") {
            VStack(alignment: .leading, spacing: 14) {
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
                layout {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(strip.connectedStripName ?? "ELK-BLEDOM")
                            .textRole(.heading)
                            .foregroundStyle(DS.Colors.ink)
                        StatusLabel(text: stripStatusText, isActive: stripStatusText != "Offline")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if strip.link == .connected {
                        Button("Disconnect") { strip.disconnect() }
                            .buttonStyle(SecondaryButtonStyle(size: .compact))
                    } else if !mac.isMovieOn {
                        Button("Connect") { strip.start() }
                            .buttonStyle(SecondaryButtonStyle(size: .compact))
                    }
                }
                if let rssi = strip.rssi, strip.link == .connected {
                    VStack(alignment: .leading, spacing: 7) {
                        SignalBar(rssi: rssi)
                        HStack {
                            Text("Signal")
                            Spacer()
                            Text("\(SignalBar.label(rssi)) · \(rssi) dBm")
                        }
                        .textRole(.caption)
                        .monospacedDigit()
                        .foregroundStyle(DS.Colors.inkMuted)
                        .accessibilityHidden(true)
                    }
                }
            }
            .padding(16)

            rowDivider
            navRow(title: "Switch or find strips", icon: "magnifyingglass", page: .strips)
            rowDivider
            navRow(title: "White balance", value: strip.calibration.isIdentity ? "Default" : "Tuned",
                   icon: "slider.horizontal.3", page: .calibration)
            rowDivider
            toggleRow(title: "Smooth colour transitions", icon: "wand.and.sparkles", isOn: $strip.smoothTransitions)
            rowDivider
            toggleRow(title: "Swap green and blue", icon: "arrow.left.arrow.right", isOn: $strip.swapGreenBlue)
                .onChange(of: strip.swapGreenBlue) { _, _ in
                    Task { await mac.syncConfigQuietly() }
                }
        }
    }

    // MARK: Appearance

    private var appearanceSection: some View {
        settingsSection("Appearance") {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    RowIcon(systemName: "circle.lefthalf.filled")
                    Text("Theme")
                        .textRole(.row)
                        .foregroundStyle(DS.Colors.ink)
                }
                SegmentedControl(options: AppearanceMode.allCases.map { .init(value: $0, title: $0.label) }, selection: $appearanceMode)
            }
            .padding(16)

            rowDivider
            NavigationLink(value: Page.quickColours) {
                HStack(spacing: 12) {
                    RowIcon(systemName: "paintpalette.fill")
                    let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 10))
                    layout {
                        Text("Quick colours")
                            .textRole(.row)
                            .foregroundStyle(DS.Colors.ink)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        HStack(spacing: 4) {
                            ForEach(Array(quickColours.colours.enumerated()), id: \.offset) { _, rgb in
                                LightDot(colour: rgb.color, size: 12)
                            }
                        }
                        .accessibilityHidden(true)
                    }
                    chevron
                }
                .settingsRow()
            }
            .buttonStyle(PressStyle())
        }
    }

    // MARK: Mac

    private var macSection: some View {
        settingsSection(
            "Mac hub & Wi-Fi relay",
            footer: "Your Mac runs movie mode, automations, and automatically relays light commands over Wi-Fi when your iPhone is out of Bluetooth range."
        ) {
            StatusRow(
                icon: "desktopcomputer",
                status: !mac.isPaired ? "Not set up" : mac.isReachable ? "Connected" : "Offline",
                isActive: mac.isPaired && mac.isReachable
            ) {
                Text("Lumi for Mac")
                    .textRole(.row)
                    .foregroundStyle(DS.Colors.ink)
            }
            .settingsRow()

            rowDivider
            actionRow(
                title: mac.isWaitingForApproval ? "Click Allow on your Mac"
                    : mac.isWorking ? "Looking for your Mac"
                    : mac.isPaired ? "Sync modes, automations & settings"
                    : "Connect your Mac",
                icon: "arrow.triangle.2.circlepath"
            ) {
                mac.attempt { try await mac.syncAutomations(patient: true) }
            }
            .disabled(mac.isWorking)
        }
    }

    // MARK: Sun and voice

    private var sunSection: some View {
        settingsSection(
            "Sun & Voice",
            footer: "Turn off Follow the Sun to hide circadian controls from Home and Automations while keeping sunrise and sunset schedules."
        ) {
            toggleRow(title: "Follow the Sun", icon: "sun.horizon.fill", isOn: $showFollowSun)
                .onChange(of: showFollowSun) { _, enabled in
                    Lights.isFollowSunFeatureEnabled = enabled
                }
            rowDivider
            navRow(title: "Solar location", value: solarLocationName ?? "Not set",
                   icon: "location.fill", page: .location)
            rowDivider
            navRow(title: "What to say to Siri", icon: "waveform.circle.fill", page: .siri)
        }
    }

    // MARK: Backup

    private var backupSection: some View {
        settingsSection("Modes & Backup") {
            actionRow(title: "Restore the original modes", icon: "arrow.counterclockwise") { presets.restoreBuiltIns() }
                .disabled(!presets.isMissingBuiltIns)

            rowDivider
            ShareLink(item: LumiBackup.current(), preview: SharePreview("Lumi backup")) {
                HStack(spacing: 12) {
                    RowIcon(systemName: "square.and.arrow.up")
                    Text("Export backup (JSON)")
                        .textRole(.row)
                        .foregroundStyle(DS.Colors.ink)
                    Spacer()
                }
                .settingsRow()
            }
            .buttonStyle(PressStyle())

            rowDivider
            actionRow(title: "Restore from backup", icon: "square.and.arrow.down") { showsImporter = true }
        }
    }

    // MARK: Section & Row Builders

    private func settingsSection<Content: View>(
        _ title: String,
        footer: String? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            GroupLabel(title: title)
                .padding(.horizontal, 4)

            VStack(alignment: .leading, spacing: 0) {
                content()
            }
            .paperCard()

            if let footer {
                Text(footer)
                    .textRole(.caption)
                    .foregroundStyle(DS.Colors.inkMuted)
                    .padding(.horizontal, 4)
            }
        }
    }

    private func navRow(
        title: String,
        value: String? = nil,
        icon: String,
        page: Page
    ) -> some View {
        NavigationLink(value: page) {
            HStack(spacing: 12) {
                RowIcon(systemName: icon)
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: 12))
                layout {
                    Text(title)
                        .textRole(.row)
                        .foregroundStyle(DS.Colors.ink)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if let value {
                        Text(value)
                            .textRole(.secondary)
                            .foregroundStyle(DS.Colors.inkMuted)
                    }
                }
                chevron
            }
            .settingsRow()
        }
        .buttonStyle(PressStyle())
    }

    private func actionRow(
        title: String,
        icon: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                RowIcon(systemName: icon)
                Text(title)
                    .textRole(.row)
                    .foregroundStyle(DS.Colors.ink)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .settingsRow()
        }
        .buttonStyle(PressStyle())
    }

    private func toggleRow(
        title: String,
        icon: String,
        isOn: Binding<Bool>
    ) -> some View {
        HStack(spacing: 12) {
            RowIcon(systemName: icon)
            Toggle(title, isOn: isOn)
                .textRole(.row)
                .foregroundStyle(DS.Colors.ink)
        }
        .settingsRow()
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.system(.footnote, weight: .semibold))
            .foregroundStyle(DS.Colors.inkMuted)
            .accessibilityHidden(true)
    }

    private var rowDivider: some View { RowDivider(isIndented: true) }

    private var stripStatusText: String {
        if strip.link == .connected { return "Connected" }
        if mac.isMovieOn { return "On Mac" }
        if Lights.isRelayingViaMac { return "Via Mac" }
        return "Offline"
    }
}

private struct SettingsRow: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
            .opacity(isEnabled ? 1 : 0.6)
    }
}

private extension View {
    func settingsRow() -> some View { modifier(SettingsRow()) }
}

/// Multi-strip discovery sheet for choosing between multiple ELK-BLEDOM controllers.
private struct StripPickerView: View {
    @State private var strip = StripController.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    GroupLabel(title: "Nearby ELK-BLEDOM controllers")
                        .padding(.horizontal, 4)

                    VStack(alignment: .leading, spacing: 0) {
                        if strip.discoveredStrips.isEmpty {
                            HStack(spacing: 12) {
                                if strip.isScanningAll { ProgressView() }
                                Text(strip.isScanningAll ? "Scanning for ELK-BLEDOM strips…" : "Tap Scan to discover nearby strips.")
                                    .textRole(.secondary)
                                    .foregroundStyle(DS.Colors.inkMuted)
                                Spacer()
                            }
                            .padding(16)
                        } else {
                            ForEach(Array(strip.discoveredStrips.enumerated()), id: \.element.id) { index, found in
                                Button {
                                    strip.selectStrip(found.id)
                                    dismiss()
                                } label: {
                                    HStack(spacing: 12) {
                                        RowIcon(systemName: "light.strip.2.fill")
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(found.name)
                                                .textRole(.row)
                                                .foregroundStyle(DS.Colors.ink)
                                            Text("\(SignalBar.label(found.rssi)) · \(found.rssi) dBm · \(found.id.uuidString.prefix(8))…")
                                                .textRole(.caption)
                                                .monospacedDigit()
                                                .foregroundStyle(DS.Colors.inkMuted)
                                            SignalBar(rssi: found.rssi)
                                                .padding(.top, 5)
                                                .accessibilityHidden(true)
                                        }
                                        Spacer()
                                        if strip.savedStripID == found.id {
                                            Image(systemName: "checkmark.circle.fill")
                                                .font(.system(.title3))
                                                .foregroundStyle(DS.Colors.signal)
                                        }
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 12)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(PressStyle())

                                if index < strip.discoveredStrips.count - 1 {
                                    RowDivider(isIndented: true)
                                }
                            }
                        }
                    }
                    .paperCard()

                    Text("If you have more than one ELK-BLEDOM strip, pick which one Lumi remembers and connects to automatically.")
                        .textRole(.caption)
                        .foregroundStyle(DS.Colors.inkMuted)
                        .padding(.horizontal, 4)
                }

                VStack(spacing: 10) {
                    Button(strip.isScanningAll ? "Scanning…" : "Scan again") { strip.scanForStrips() }
                        .buttonStyle(SecondaryButtonStyle(fillsWidth: true))
                        .disabled(strip.isScanningAll)

                    Button("Forget remembered strip", role: .destructive) {
                        strip.forgetStrip()
                        dismiss()
                    }
                    .buttonStyle(SecondaryButtonStyle(fillsWidth: true, isDestructive: true))
                }
            }
            .padding(20)
        }
        .onAppCanvas()
        .navigationTitle("LED Strips")
        .navigationBarTitleDisplayMode(.inline)
        .doneButton()
        .onAppear { strip.scanForStrips() }
    }
}
