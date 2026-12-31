import SwiftUI

/// Built-in BLE Diagnostics & ELK-BLEDOM packet tester (eliminates bouncing back and forth to nRF Connect).
struct StripLabView: View {
    @State private var strip = StripController.shared
    @State private var rawHex = "7e 00 04 01 00 00 00 00 ef"
    @State private var timerHour = 19
    @State private var timerMinute = 0
    @State private var statusBanner: String?
    private var isStatusError: Bool { statusBanner?.hasPrefix("Invalid") == true }
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Telemetry
                section("Connection telemetry") {
                    telemetryRow("Link", value: String(describing: strip.link))
                    rowDivider
                    telemetryRow("Peripheral", value: strip.connectedStripName ?? "None")
                    rowDivider
                    telemetryRow("Signal (RSSI)", value: strip.rssi.map { "\($0) dBm" } ?? "—")
                    rowDivider
                    telemetryRow("Held by another app", value: strip.isHeldByAnotherApp ? "Yes" : "No")
                    rowDivider
                    Button("Refresh RSSI") { strip.readRSSI() }
                        .buttonStyle(SecondaryButtonStyle(fillsWidth: true))
                        .disabled(strip.link != .connected)
                        .padding(14)
                }

                // Quick Hardware Verification
                section(
                    "Hardware verification tests",
                    footer: "Verify colour byte order, power, and whether effect speed packets respond on your ELK-BLEDOM firmware."
                ) {
                    VStack(spacing: 8) {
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
                    }
                    .padding(14)
                    .disabled(strip.link != .connected)
                    .opacity(strip.link == .connected ? 1 : 0.6)
                }

                // Hardware Timer Probe
                section(
                    "On-chip hardware timer probe",
                    footer: "Some ELK-BLEDOM chips keep an internal clock and schedule that runs even without your iPhone or Mac nearby."
                ) {
                    VStack(alignment: .leading, spacing: 12) {
                        Button("Sync controller clock (0x83)") {
                            strip.syncHardwareClock()
                            statusBanner = "Sent clock sync packet (0x83) to strip."
                        }
                        .buttonStyle(SecondaryButtonStyle(fillsWidth: true))

                        Stepper(value: $timerHour, in: 0...23) {
                            HStack(spacing: 6) {
                                Text("On-chip ON")
                                    .textRole(.body)
                                    .foregroundStyle(DS.Colors.inkMuted)
                                Text(String(format: "%02d:%02d", timerHour, timerMinute))
                                    .textRole(.row)
                                    .monospacedDigit()
                                    .foregroundStyle(DS.Colors.ink)
                            }
                        }

                        HStack(spacing: 8) {
                            Button {
                                strip.setHardwareTimer(on: true, hour: timerHour, minute: timerMinute, days: Set(1...7), enabled: true)
                                statusBanner = "Sent onboard hardware ON timer packet."
                            } label: {
                                Text("Send ON (0x82)").lineLimit(1).minimumScaleFactor(0.7)
                            }
                            .buttonStyle(SecondaryButtonStyle(fillsWidth: true))

                            Button("Disable timer") {
                                strip.setHardwareTimer(on: true, hour: timerHour, minute: timerMinute, days: Set(1...7), enabled: false)
                                statusBanner = "Sent hardware timer disable packet."
                            }
                            .buttonStyle(SecondaryButtonStyle(fillsWidth: true))
                        }

                        if let statusBanner {
                            Text(statusBanner)
                                .textRole(.caption)
                                .foregroundStyle(isStatusError ? DS.Colors.alert : DS.Colors.ink)
                        }
                    }
                    .padding(14)
                    .disabled(strip.link != .connected)
                    .opacity(strip.link == .connected ? 1 : 0.6)
                }

                // Raw Hex Sender
                section("Raw hex packet (characteristic FFF3)") {
                    VStack(spacing: 12) {
                        TextField("7e 00 04 01 00 00 00 00 ef", text: $rawHex)
                            .font(.system(.callout, design: .monospaced))
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .field()

                        Button("Send raw bytes") {
                            if let bytes = parseHex(rawHex) {
                                strip.sendRawPacket(bytes)
                                statusBanner = "Sent \(bytes.count) raw bytes."
                            } else {
                                statusBanner = "Invalid hex string — use space-separated bytes like 7e 00 04 01 00 00 00 00 ef."
                            }
                        }
                        .buttonStyle(PrimaryButtonStyle(fillsWidth: true))
                        .disabled(strip.link != .connected)
                    }
                    .padding(14)
                }

                // Live Packet Log
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        GroupLabel(title: "Live packet log")
                        Spacer()
                        if !strip.packetLog.isEmpty {
                            Button("Clear") { strip.clearPacketLog() }
                                .buttonStyle(SecondaryButtonStyle(size: .compact))
                        }
                    }
                    .padding(.horizontal, 4)

                    VStack(alignment: .leading, spacing: 0) {
                        if strip.packetLog.isEmpty {
                            Text("No packets sent in this session yet.")
                                .textRole(.secondary)
                                .foregroundStyle(DS.Colors.inkMuted)
                                .padding(16)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        } else {
                            ForEach(Array(strip.packetLog.enumerated()), id: \.element.id) { index, entry in
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(entry.summary)
                                            .textRole(.secondary, weight: .medium)
                                            .foregroundStyle(DS.Colors.ink)
                                        Spacer()
                                        Text(entry.date, style: .time)
                                            .textRole(.caption)
                                            .monospacedDigit()
                                            .foregroundStyle(DS.Colors.inkMuted)
                                    }
                                    Text(entry.hex)
                                        .font(.system(.footnote, design: .monospaced))
                                        .foregroundStyle(DS.Colors.inkMuted)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 11)

                                if index < strip.packetLog.count - 1 {
                                    rowDivider
                                }
                            }
                        }
                    }
                    .paperCard(radius: DS.Radius.list)
                }
            }
            .padding(20)
        }
        .onCanvas()
        .navigationTitle("Strip Lab")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
                    .fontWeight(.semibold)
            }
        }
    }

    private func section<Content: View>(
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

    private func telemetryRow(_ label: String, value: String) -> some View {
        HStack {
            Text(label)
                .textRole(.row)
                .foregroundStyle(DS.Colors.ink)
            Spacer()
            Text(value)
                .textRole(.secondary)
                .monospacedDigit()
                .foregroundStyle(DS.Colors.inkMuted)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var rowDivider: some View { RowDivider() }

    private func quickTest(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(title).lineLimit(1).minimumScaleFactor(0.6) }
            .buttonStyle(SecondaryButtonStyle(size: .compact, fillsWidth: true))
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
