import SwiftUI
import UniformTypeIdentifiers

struct SettingsScreen: View {
    @State private var strip = StripController.shared
    @State private var mac = MacLink.shared
    @State private var presets = PresetStore.shared
    @AppStorage("appearanceMode") private var appearanceMode: AppearanceMode = .system
    @AppStorage(Lights.showFollowSunKey) private var showFollowSun = true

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
                        HStack(spacing: 12) {
                            TintedIconTile(
                                systemName: "light.strip.2.fill",
                                color: strip.link == .connected ? DS.Colors.green : DS.Colors.blue,
                                size: 34,
                                iconSize: 15
                            )
                            VStack(alignment: .leading, spacing: 2) {
                                Text(strip.connectedStripName ?? "ELK-BLEDOM")
                                    .font(DS.Font.rowLabel(15))
                                    .foregroundStyle(DS.Colors.ink)
                                    .lineLimit(1)
                                if let rssi = strip.rssi, strip.link == .connected {
                                    Text("Signal \(rssi) dBm · \(signalLabel(rssi))")
                                        .font(DS.Font.rowMetric(12))
                                        .foregroundStyle(DS.Colors.inkMuted)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                }
                            }
                            Spacer(minLength: 6)
                            DSPillBadge(
                                text: stripStatusText.uppercased(),
                                tone: stripStatusTone
                            )
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 13)

                        if strip.link == .connected {
                            rowDivider
                            actionRow(
                                title: "Disconnect",
                                icon: "bolt.slash.fill",
                                iconColor: DS.Colors.destructive,
                                titleColor: DS.Colors.destructive
                            ) { strip.disconnect() }
                        } else if !mac.isMovieOn {
                            rowDivider
                            actionRow(
                                title: "Connect",
                                icon: "dot.radiowaves.left.and.right",
                                iconColor: DS.Colors.green,
                                titleColor: DS.Colors.greenLift
                            ) { strip.start() }
                        }

                        rowDivider
                        navRow(
                            title: "Switch or find strips",
                            icon: "magnifyingglass",
                            iconColor: DS.Colors.blue
                        ) { showsStripPicker = true }

                        rowDivider
                        navRow(
                            title: "White-balance calibration",
                            value: strip.calibration.isIdentity ? "Default" : "Tuned",
                            icon: "slider.horizontal.3",
                            iconColor: DS.Colors.teal
                        ) { showsCalibration = true }

                        rowDivider
                        toggleRow(
                            title: "Smooth colour transitions",
                            icon: "wand.and.sparkles",
                            iconColor: DS.Colors.purple,
                            isOn: $strip.smoothTransitions
                        )

                        rowDivider
                        toggleRow(
                            title: "Swap green and blue",
                            icon: "arrow.left.arrow.right",
                            iconColor: DS.Colors.cyan,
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
                                TintedIconTile(systemName: "circle.lefthalf.filled", color: DS.Colors.indigo, size: 32, iconSize: 15)
                                Text("Theme")
                                    .font(DS.Font.rowLabel(14.5))
                                    .foregroundStyle(DS.Colors.ink)
                                Spacer()
                            }
                            DSPillSegmentedControl(
                                options: AppearanceMode.allCases.map { .init(value: $0, title: $0.label) },
                                selection: $appearanceMode,
                                compact: true
                            )
                        }
                        .padding(16)
                    }

                    // Mac Hub Section
                    settingsSection(
                        "Mac hub & Wi-Fi relay",
                        footer: "Your Mac runs movie mode, automations, and automatically relays light commands over Wi-Fi when your iPhone is out of Bluetooth range."
                    ) {
                        HStack(spacing: 12) {
                            TintedIconTile(
                                systemName: "desktopcomputer",
                                color: mac.isPaired && mac.isReachable ? DS.Colors.green : DS.Colors.cyan,
                                size: 32,
                                iconSize: 15
                            )
                            Text("Lumi for Mac")
                                .font(DS.Font.rowLabel(14.5))
                                .foregroundStyle(DS.Colors.ink)
                            Spacer()
                            DSPillBadge(
                                text: (!mac.isPaired ? "Not set up" : mac.isReachable ? "Connected" : "Offline").uppercased(),
                                tone: !mac.isPaired ? .neutral : (mac.isReachable ? .green : .amber)
                            )
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 13)

                        rowDivider
                        actionRow(
                            title: mac.isWaitingForApproval ? "Click Allow on your Mac"
                                : mac.isWorking ? "Looking for your Mac"
                                : mac.isPaired ? "Sync modes, automations & settings"
                                : "Connect your Mac",
                            icon: "arrow.triangle.2.circlepath",
                            iconColor: DS.Colors.green,
                            titleColor: mac.isWorking ? DS.Colors.inkFaint : DS.Colors.greenLift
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
                            iconColor: DS.Colors.amber,
                            isOn: $showFollowSun
                        )
                        .onChange(of: showFollowSun) { _, enabled in
                            Lights.isFollowSunFeatureEnabled = enabled
                        }

                        rowDivider
                        navRow(
                            title: "Solar location",
                            value: SolarLocation.load()?.name ?? "Not set",
                            icon: "location.fill",
                            iconColor: DS.Colors.blue
                        ) { showsLocation = true }

                        rowDivider
                        navRow(
                            title: "What to say to Siri",
                            icon: "waveform.circle.fill",
                            iconColor: DS.Colors.pink
                        ) { showsSiri = true }
                    }

                    // Modes & Backup Section
                    settingsSection("Modes & Backup") {
                        actionRow(
                            title: "Restore the original modes",
                            icon: "arrow.counterclockwise",
                            iconColor: DS.Colors.blue,
                            titleColor: presets.isMissingBuiltIns ? DS.Colors.ink : DS.Colors.inkFaint
                        ) { presets.restoreBuiltIns() }
                        .disabled(!presets.isMissingBuiltIns)

                        if let url = exportURL {
                            rowDivider
                            ShareLink(item: url) {
                                HStack(spacing: 12) {
                                    TintedIconTile(systemName: "square.and.arrow.up", color: DS.Colors.teal, size: 32, iconSize: 15)
                                    Text("Export backup (JSON)")
                                        .font(DS.Font.rowLabel(14.5))
                                        .foregroundStyle(DS.Colors.ink)
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(DS.Colors.inkFaint)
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
                            icon: "square.and.arrow.down",
                            iconColor: DS.Colors.indigo,
                            titleColor: DS.Colors.ink
                        ) { showsImporter = true }
                    }

                    // Diagnostics Section
                    settingsSection("Diagnostics") {
                        navRow(
                            title: "Strip Lab & packet log",
                            icon: "wrench.and.screwdriver.fill",
                            iconColor: DS.Colors.slate
                        ) { showsStripLab = true }
                    }

                    // Version Footer
                    HStack(spacing: 6) {
                        Text("lumi")
                            .font(DS.Font.wordmark(12))
                        Text(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                            .font(DS.Font.rowMetric(12))
                    }
                    .foregroundStyle(DS.Colors.inkFaint)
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
            DSEyebrow(title: title)
                .padding(.horizontal, 4)

            VStack(alignment: .leading, spacing: 0) {
                content()
            }
            .topLitCard(radius: DS.Radius.card)

            if let footer {
                Text(footer)
                    .font(.caption)
                    .foregroundStyle(DS.Colors.inkFaint)
                    .padding(.horizontal, 4)
            }
        }
    }

    private func navRow(
        title: String,
        value: String? = nil,
        icon: String,
        iconColor: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                TintedIconTile(systemName: icon, color: iconColor, size: 32, iconSize: 15)
                Text(title)
                    .font(DS.Font.rowLabel(14.5))
                    .foregroundStyle(DS.Colors.ink)
                Spacer(minLength: 8)
                if let value {
                    Text(value)
                        .font(.system(size: 13.5, weight: .medium, design: .rounded))
                        .foregroundStyle(DS.Colors.inkMuted)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(DS.Colors.inkFaint)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func actionRow(
        title: String,
        icon: String,
        iconColor: Color,
        titleColor: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                TintedIconTile(systemName: icon, color: iconColor, size: 32, iconSize: 15)
                Text(title)
                    .font(DS.Font.rowLabel(14.5))
                    .foregroundStyle(titleColor)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func toggleRow(
        title: String,
        icon: String,
        iconColor: Color,
        isOn: Binding<Bool>
    ) -> some View {
        HStack(spacing: 12) {
            TintedIconTile(systemName: icon, color: iconColor, size: 32, iconSize: 15)
            Toggle(title, isOn: isOn)
                .font(DS.Font.rowLabel(14.5))
                .foregroundStyle(DS.Colors.ink)
                .tint(DS.Colors.iosGreen)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private var rowDivider: some View {
        Rectangle()
            .fill(DS.Colors.hairSoft)
            .frame(height: 1)
            .padding(.leading, 60)
    }

    private var stripStatusText: String {
        if strip.link == .connected { return "Connected" }
        if mac.isMovieOn { return "On Mac" }
        if Lights.isRelayingViaMac { return "Via Mac" }
        return "Offline"
    }

    private var stripStatusTone: DSPillBadge.Tone {
        if strip.link == .connected { return .green }
        if mac.isMovieOn || Lights.isRelayingViaMac { return .cyan }
        return .neutral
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

/// Multi-strip discovery sheet for choosing between multiple ELK-BLEDOM controllers.
private struct StripPickerView: View {
    @State private var strip = StripController.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    DSEyebrow(title: "Nearby ELK-BLEDOM controllers")
                        .padding(.horizontal, 4)

                    VStack(alignment: .leading, spacing: 0) {
                        if strip.discoveredStrips.isEmpty {
                            HStack(spacing: 12) {
                                if strip.isScanningAll { ProgressView() }
                                Text(strip.isScanningAll ? "Scanning for ELK-BLEDOM strips…" : "Tap Scan to discover nearby strips.")
                                    .font(.subheadline)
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
                                        TintedIconTile(systemName: "light.strip.2.fill", color: DS.Colors.blue, size: 32, iconSize: 14)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(found.name)
                                                .font(DS.Font.rowLabel(15))
                                                .foregroundStyle(DS.Colors.ink)
                                            Text("\(found.rssi) dBm · \(found.id.uuidString.prefix(8))…")
                                                .font(.system(size: 12, design: .monospaced).monospacedDigit())
                                                .foregroundStyle(DS.Colors.inkFaint)
                                        }
                                        Spacer()
                                        if strip.savedStripID == found.id {
                                            Image(systemName: "checkmark.circle.fill")
                                                .font(.system(size: 20))
                                                .foregroundStyle(DS.Colors.green)
                                        }
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 12)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)

                                if index < strip.discoveredStrips.count - 1 {
                                    Rectangle()
                                        .fill(DS.Colors.hairSoft)
                                        .frame(height: 1)
                                        .padding(.leading, 60)
                                }
                            }
                        }
                    }
                    .topLitCard(radius: DS.Radius.card)

                    Text("If you have more than one ELK-BLEDOM strip, pick which one Lumi remembers and connects to automatically.")
                        .font(.caption)
                        .foregroundStyle(DS.Colors.inkFaint)
                        .padding(.horizontal, 4)
                }

                VStack(spacing: 10) {
                    Button(strip.isScanningAll ? "Scanning…" : "Scan again") { strip.scanForStrips() }
                        .buttonStyle(DSRecessedButtonStyle())
                        .disabled(strip.isScanningAll)

                    Button("Forget remembered strip", role: .destructive) {
                        strip.forgetStrip()
                        dismiss()
                    }
                    .buttonStyle(DSDestructiveButtonStyle())
                }
            }
            .padding(20)
        }
        .background(DS.Colors.ground.ignoresSafeArea())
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
