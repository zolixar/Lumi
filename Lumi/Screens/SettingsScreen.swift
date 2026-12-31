import SwiftUI
import UniformTypeIdentifiers

struct SettingsScreen: View {
    @State private var strip = StripController.shared
    @State private var mac = MacLink.shared
    @State private var presets = PresetStore.shared
    @State private var accent = AccentSetting.shared
    @AppStorage("appearanceMode") private var appearanceMode: AppearanceMode = .system
    @AppStorage(Lights.showFollowSunKey) private var showFollowSun = true

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var showsSiri = false
    @State private var showsCalibration = false
    @State private var showsLocation = false
    @State private var showsStripPicker = false
    @State private var showsStripLab = false
    @State private var showsImporter = false
    @State private var backupMessage: String?

    var body: some View {
        RoomScreen(title: "Settings") {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Strip Section
                    settingsSection("Strip") {
                        StatusRow(icon: "light.strip.2.fill", status: stripStatusText, isActive: stripStatusText != "Offline") {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(strip.connectedStripName ?? "ELK-BLEDOM")
                                    .textRole(.row)
                                    .foregroundStyle(DS.Colors.ink)
                                if let rssi = strip.rssi, strip.link == .connected {
                                    Text("Signal \(rssi) dBm · \(signalLabel(rssi))")
                                        .textRole(.caption)
                                        .monospacedDigit()
                                        .foregroundStyle(DS.Colors.inkMuted)
                                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                                        .minimumScaleFactor(0.85)
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 13)

                        if strip.link == .connected {
                            rowDivider
                            actionRow(
                                title: "Disconnect",
                                icon: "bolt.slash.fill"
                            ) { strip.disconnect() }
                        } else if !mac.isMovieOn {
                            rowDivider
                            actionRow(
                                title: "Connect",
                                icon: "dot.radiowaves.left.and.right"
                            ) { strip.start() }
                        }

                        rowDivider
                        navRow(
                            title: "Switch or find strips",
                            icon: "magnifyingglass"
                        ) { showsStripPicker = true }

                        rowDivider
                        navRow(
                            title: "White-balance calibration",
                            value: strip.calibration.isIdentity ? "Default" : "Tuned",
                            icon: "slider.horizontal.3"
                        ) { showsCalibration = true }

                        rowDivider
                        toggleRow(
                            title: "Smooth colour transitions",
                            icon: "wand.and.sparkles",
                            isOn: $strip.smoothTransitions
                        )

                        rowDivider
                        toggleRow(
                            title: "Swap green and blue",
                            icon: "arrow.left.arrow.right",
                            isOn: $strip.swapGreenBlue
                        )
                        .onChange(of: strip.swapGreenBlue) { _, _ in
                            Task { await mac.syncConfigQuietly() }
                        }
                    }

                    // Appearance Section
                    settingsSection("Appearance") {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 12) {
                                RowIcon(systemName: "circle.lefthalf.filled")
                                Text("Theme")
                                    .textRole(.row)
                                    .foregroundStyle(DS.Colors.ink)
                                Spacer()
                            }
                            SegmentedControl(
                                options: AppearanceMode.allCases.map { .init(value: $0, title: $0.label) },
                                selection: $appearanceMode
                            )
                        }
                        .padding(16)

                        rowDivider
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 12) {
                                RowIcon(systemName: "paintbrush.fill")
                                Text("Accent colour")
                                    .textRole(.row)
                                    .foregroundStyle(DS.Colors.ink)
                                Spacer()
                                Text(accent.choice.name)
                                    .textRole(.secondary)
                                    .foregroundStyle(DS.Colors.inkMuted)
                                    .accessibilityHidden(true)
                            }
                            AccentPicker()
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 16)
                        .padding(.bottom, 10)
                        .onChange(of: accent.choice) { WidgetBridge.redraw() }
                    }

                    // Mac Hub Section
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
                        .padding(.horizontal, 16)
                        .padding(.vertical, 13)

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

                    // Sun & Voice Section
                    settingsSection(
                        "Sun & Voice",
                        footer: "Turn off Follow the Sun to hide circadian controls from Home and Automations while keeping sunrise and sunset schedules."
                    ) {
                        toggleRow(
                            title: "Follow the Sun",
                            icon: "sun.horizon.fill",
                            isOn: $showFollowSun
                        )
                        .onChange(of: showFollowSun) { _, enabled in
                            Lights.isFollowSunFeatureEnabled = enabled
                        }

                        rowDivider
                        navRow(
                            title: "Solar location",
                            value: SolarLocation.load()?.name ?? "Not set",
                            icon: "location.fill"
                        ) { showsLocation = true }

                        rowDivider
                        navRow(
                            title: "What to say to Siri",
                            icon: "waveform.circle.fill"
                        ) { showsSiri = true }
                    }

                    // Modes & Backup Section
                    settingsSection("Modes & Backup") {
                        actionRow(
                            title: "Restore the original modes",
                            icon: "arrow.counterclockwise"
                        ) { presets.restoreBuiltIns() }
                        .disabled(!presets.isMissingBuiltIns)

                        if let url = exportURL {
                            rowDivider
                            ShareLink(item: url) {
                                HStack(spacing: 12) {
                                    RowIcon(systemName: "square.and.arrow.up")
                                    Text("Export backup (JSON)")
                                        .textRole(.row)
                                        .foregroundStyle(DS.Colors.ink)
                                    Spacer()
                                    chevron
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }

                        rowDivider
                        actionRow(
                            title: "Restore from backup",
                            icon: "square.and.arrow.down"
                        ) { showsImporter = true }
                    }

                    // Diagnostics Section
                    settingsSection("Diagnostics") {
                        navRow(
                            title: "Strip Lab & packet log",
                            icon: "wrench.and.screwdriver.fill"
                        ) { showsStripLab = true }
                    }

                    // Version Footer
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
        }
        .sheet(isPresented: $showsSiri) { SiriHelpView() }
        .sheet(isPresented: $showsCalibration) { NavigationStack { CalibrationView() } }
        .sheet(isPresented: $showsLocation) { NavigationStack { LocationSettingsView() } }
        .sheet(isPresented: $showsStripPicker) { NavigationStack { StripPickerView() } }
        .sheet(isPresented: $showsStripLab) { NavigationStack { StripLabView() } }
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
            .paperCard(radius: DS.Radius.list)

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
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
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
        .buttonStyle(.plain)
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
        .buttonStyle(.plain)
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

    private func signalLabel(_ rssi: Int) -> String {
        switch rssi {
        case (-55)...: "Excellent"
        case (-70)...: "Good"
        case (-82)...: "Fair"
        default: "Weak"
        }
    }

    private var exportURL: URL? {
        guard let data = try? LumiBackup.encode(.current()) else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Lumi-Backup.json")
        try? data.write(to: url, options: .atomic)
        return url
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
                                            Text("\(found.rssi) dBm · \(found.id.uuidString.prefix(8))…")
                                                .textRole(.caption)
                                                .monospacedDigit()
                                                .foregroundStyle(DS.Colors.inkMuted)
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
                                .buttonStyle(.plain)

                                if index < strip.discoveredStrips.count - 1 {
                                    RowDivider(isIndented: true)
                                }
                            }
                        }
                    }
                    .paperCard(radius: DS.Radius.list)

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
        .onCanvas()
        .navigationTitle("LED Strips")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
                    .fontWeight(.semibold)
            }
        }
        .onAppear { strip.scanForStrips() }
    }
}
