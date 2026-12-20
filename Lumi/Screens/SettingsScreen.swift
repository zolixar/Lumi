import SwiftUI
import UniformTypeIdentifiers

struct SettingsScreen: View {
    @State private var strip = StripController.shared
    @State private var mac = MacLink.shared
    @State private var presets = PresetStore.shared

    @State private var showsSiri = false
    @State private var showsCalibration = false
    @State private var showsLocation = false
    @State private var showsStripPicker = false
    @State private var showsStripLab = false
    @State private var showsImporter = false
    @State private var backupMessage: String?

    var body: some View {
        RoomScreen(title: "Settings") {
            List {
                Group {
                    Section("Strip") {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(strip.connectedStripName ?? "ELK-BLEDOM")
                                if let rssi = strip.rssi, strip.link == .connected {
                                    Text("Signal \(rssi) dBm · \(signalLabel(rssi))")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            Text(stripStatusText)
                                .foregroundStyle(.secondary)
                        }

                        if strip.link == .connected {
                            Button("Disconnect") { strip.disconnect() }
                        } else if !mac.isMovieOn {
                            Button("Connect") { strip.start() }
                        }

                        Button { showsStripPicker = true } label: {
                            LabeledContent("Switch or find strips") {
                                Image(systemName: "chevron.right").font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                        .foregroundStyle(.white)

                        Button { showsCalibration = true } label: {
                            LabeledContent("White-balance calibration", value: strip.calibration.isIdentity ? "Default" : "Tuned")
                        }
                        .foregroundStyle(.white)

                        Toggle("Smooth colour transitions", isOn: $strip.smoothTransitions)
                        Toggle("Swap green and blue", isOn: $strip.swapGreenBlue)
                            .onChange(of: strip.swapGreenBlue) { _, _ in
                                Task { await mac.syncConfigQuietly() }
                            }
                    }

                    Section {
                        LabeledContent("Lumi for Mac", value: !mac.isPaired ? "Not set up" : mac.isReachable ? "Connected" : "Not reachable")
                        Button(mac.isWaitingForApproval ? "Click Allow on your Mac" : mac.isWorking ? "Looking for your Mac" : mac.isPaired ? "Sync modes, automations & settings" : "Connect your Mac") {
                            mac.attempt { try await mac.syncAutomations(patient: true) }
                        }
                        .disabled(mac.isWorking)
                    } header: {
                        Text("Mac hub & Wi-Fi relay")
                    } footer: {
                        Text("Your Mac runs movie mode, automations, and automatically relays light commands over Wi-Fi when your iPhone is out of Bluetooth range.")
                    }

                    Section("Sun & Circadian") {
                        Button { showsLocation = true } label: {
                            LabeledContent("Solar location", value: SolarLocation.load()?.name ?? "Not set")
                        }
                        .foregroundStyle(.white)
                    }

                    Section("Voice & Shortcuts") {
                        Button("What to say to Siri") { showsSiri = true }
                    }

                    Section("Modes & Backup") {
                        Button("Restore the original modes") { presets.restoreBuiltIns() }
                            .disabled(!presets.isMissingBuiltIns)
                        if let url = exportURL {
                            ShareLink(item: url) {
                                Label("Export backup (JSON)", systemImage: "square.and.arrow.up")
                            }
                        }
                        Button { showsImporter = true } label: {
                            Label("Restore from backup", systemImage: "square.and.arrow.down")
                        }
                    }

                    Section("Diagnostics") {
                        Button { showsStripLab = true } label: {
                            LabeledContent("Strip Lab & packet log") {
                                Image(systemName: "wrench.and.screwdriver.fill")
                                    .foregroundStyle(Color.accent)
                            }
                        }
                        .foregroundStyle(.white)
                    }

                    Section {} footer: {
                        Text("Lumi \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")")
                            .frame(maxWidth: .infinity)
                    }
                }
                .listRowBackground(Color.panel)
            }
            .scrollContentBackground(.hidden)
        }
        .sheet(isPresented: $showsSiri) { SiriHelpView() }
        .sheet(isPresented: $showsCalibration) { NavigationStack { CalibrationView() }.preferredColorScheme(.dark) }
        .sheet(isPresented: $showsLocation) { NavigationStack { LocationSettingsView() }.preferredColorScheme(.dark) }
        .sheet(isPresented: $showsStripPicker) { NavigationStack { StripPickerView() }.preferredColorScheme(.dark) }
        .sheet(isPresented: $showsStripLab) { NavigationStack { StripLabView() }.preferredColorScheme(.dark) }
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

    private var stripStatusText: String {
        if strip.link == .connected { return "Connected" }
        if mac.isMovieOn { return "Used by your Mac" }
        if Lights.isRelayingViaMac { return "Via your Mac" }
        return "Not connected"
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
        List {
            Section {
                if strip.discoveredStrips.isEmpty {
                    HStack(spacing: 12) {
                        if strip.isScanningAll { ProgressView() }
                        Text(strip.isScanningAll ? "Scanning for ELK-BLEDOM strips…" : "Tap Scan to discover nearby strips.")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    ForEach(strip.discoveredStrips) { found in
                        Button {
                            strip.selectStrip(found.id)
                            dismiss()
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(found.name).font(.headline)
                                    Text("\(found.rssi) dBm · \(found.id.uuidString.prefix(8))…")
                                        .font(.caption.monospaced())
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if strip.savedStripID == found.id {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.accent)
                                }
                            }
                        }
                        .foregroundStyle(.white)
                    }
                }
            } header: {
                Text("Nearby ELK-BLEDOM controllers")
            } footer: {
                Text("If you have more than one ELK-BLEDOM strip, pick which one Lumi remembers and connects to automatically.")
            }
            .listRowBackground(Color.panel)

            Section {
                Button(strip.isScanningAll ? "Scanning…" : "Scan again") { strip.scanForStrips() }
                    .disabled(strip.isScanningAll)
                Button("Forget remembered strip", role: .destructive) {
                    strip.forgetStrip()
                    dismiss()
                }
            }
            .listRowBackground(Color.panel)
        }
        .scrollContentBackground(.hidden)
        .background(Color.skirting)
        .navigationTitle("LED Strips")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        .onAppear { strip.scanForStrips() }
    }
}
