import SwiftUI

/// Built-in BLE Diagnostics & ELK-BLEDOM packet tester (eliminates bouncing back and forth to nRF Connect).
struct StripLabView: View {
    @State private var strip = StripController.shared
    @State private var rawHex = "7e 00 04 01 00 00 00 00 ef"
    @State private var timerHour = 19
    @State private var timerMinute = 0
    @State private var statusBanner: String?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            Section("Connection telemetry") {
                LabeledContent("Link", value: String(describing: strip.link))
                LabeledContent("Peripheral", value: strip.connectedStripName ?? "None")
                LabeledContent("Signal (RSSI)", value: strip.rssi.map { "\($0) dBm" } ?? "—")
                LabeledContent("Held by another app", value: strip.isHeldByAnotherApp ? "Yes" : "No")
                Button("Refresh RSSI") { strip.readRSSI() }
                    .disabled(strip.link != .connected)
            }
            .listRowBackground(Color.panel)

            Section {
                HStack(spacing: 8) {
                    quickTest("Power ON") { strip.setPower(true) }
                    quickTest("Power OFF") { strip.setPower(false) }
                }
                HStack(spacing: 8) {
                    quickTest("Red") { strip.setColour(RGB(255, 0, 0), animated: false) }
                    quickTest("Green") { strip.setColour(RGB(0, 255, 0), animated: false) }
                    quickTest("Blue") { strip.setColour(RGB(0, 0, 255), animated: false) }
                }
                HStack(spacing: 8) {
                    quickTest("Fade 7") { strip.setEffect(.with(code: 0x8a)) }
                    quickTest("Speed 10") { strip.setEffectSpeed(10) }
                    quickTest("Speed 95") { strip.setEffectSpeed(95) }
                }
            } header: {
                Text("Hardware verification tests")
            } footer: {
                Text("Verify colour byte order, power, and whether effect speed packets respond on your ELK-BLEDOM firmware.")
            }
            .disabled(strip.link != .connected)
            .listRowBackground(Color.panel)

            Section {
                Button("Sync controller clock (0x83)") {
                    strip.syncHardwareClock()
                    statusBanner = "Sent clock sync packet (0x83) to strip."
                }
                HStack {
                    Stepper("On-chip ON: \(String(format: "%02d:%02d", timerHour, timerMinute))",
                            value: $timerHour, in: 0...23)
                }
                HStack(spacing: 10) {
                    Button("Send ON timer (0x82)") {
                        strip.setHardwareTimer(on: true, hour: timerHour, minute: timerMinute, days: Set(1...7), enabled: true)
                        statusBanner = "Sent onboard hardware ON timer packet."
                    }
                    .buttonStyle(.bordered)
                    Button("Disable ON timer") {
                        strip.setHardwareTimer(on: true, hour: timerHour, minute: timerMinute, days: Set(1...7), enabled: false)
                        statusBanner = "Sent hardware timer disable packet."
                    }
                    .buttonStyle(.bordered)
                }
                if let statusBanner {
                    Text(statusBanner).font(.caption).foregroundStyle(Color.accent)
                }
            } header: {
                Text("On-chip hardware timer probe")
            } footer: {
                Text("Some ELK-BLEDOM chips keep an internal clock and schedule that runs even without your iPhone or Mac nearby.")
            }
            .disabled(strip.link != .connected)
            .listRowBackground(Color.panel)

            Section("Raw hex packet (characteristic FFF3)") {
                TextField("7e 00 04 01 00 00 00 00 ef", text: $rawHex)
                    .font(.footnote.monospaced())
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                Button("Send raw bytes") {
                    if let bytes = parseHex(rawHex) {
                        strip.sendRawPacket(bytes)
                        statusBanner = "Sent \(bytes.count) raw bytes."
                    } else {
                        statusBanner = "Invalid hex string — use space-separated bytes like 7e 00 04 01 00 00 00 00 ef."
                    }
                }
                .disabled(strip.link != .connected)
            }
            .listRowBackground(Color.panel)

            Section {
                if strip.packetLog.isEmpty {
                    Text("No packets sent in this session yet.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(strip.packetLog) { entry in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text(entry.summary).font(.caption.weight(.semibold))
                                Spacer()
                                Text(entry.date, style: .time).font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                            }
                            Text(entry.hex)
                                .font(.caption2.monospaced())
                                .foregroundStyle(Color.accent)
                        }
                    }
                }
            } header: {
                HStack {
                    Text("Live packet log")
                    Spacer()
                    if !strip.packetLog.isEmpty {
                        Button("Clear") { strip.clearPacketLog() }
                            .font(.caption)
                    }
                }
            }
            .listRowBackground(Color.panel)
        }
        .scrollContentBackground(.hidden)
        .background(Color.skirting)
        .navigationTitle("Strip Lab")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
        }
    }

    private func quickTest(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(.bordered)
            .controlSize(.small)
            .frame(maxWidth: .infinity)
    }

    private func parseHex(_ text: String) -> Data? {
        let cleaned = text.replacingOccurrences(of: "0x", with: "")
            .split { $0.isWhitespace || $0 == "," }
        guard !cleaned.isEmpty else { return nil }
        var bytes: [UInt8] = []
        for token in cleaned {
            guard token.count <= 2, let byte = UInt8(token, radix: 16) else { return nil }
            bytes.append(byte)
        }
        return Data(bytes)
    }
}
