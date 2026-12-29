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
                        .buttonStyle(DSRecessedButtonStyle())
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
                    .opacity(strip.link == .connected ? 1 : 0.45)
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
                        .buttonStyle(DSRecessedButtonStyle())

                        Stepper(value: $timerHour, in: 0...23) {
                            HStack(spacing: 6) {
                                Text("On-chip ON")
                                    .font(DS.Font.rowLabel(14))
                                    .foregroundStyle(DS.Colors.inkMuted)
                                Text(String(format: "%02d:%02d", timerHour, timerMinute))
                                    .font(DS.Font.rowMetric(14.5))
                                    .foregroundStyle(DS.Colors.ink)
                            }
                        }

                        HStack(spacing: 8) {
                            Button("Send ON (0x82)") {
                                strip.setHardwareTimer(on: true, hour: timerHour, minute: timerMinute, days: Set(1...7), enabled: true)
                                statusBanner = "Sent onboard hardware ON timer packet."
                            }
                            .buttonStyle(DSRecessedButtonStyle())

                            Button("Disable timer") {
                                strip.setHardwareTimer(on: true, hour: timerHour, minute: timerMinute, days: Set(1...7), enabled: false)
                                statusBanner = "Sent hardware timer disable packet."
                            }
                            .buttonStyle(DSRecessedButtonStyle())
                        }

                        if let statusBanner {
                            Text(statusBanner)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(DS.Colors.greenLift)
                        }
                    }
                    .padding(14)
                    .disabled(strip.link != .connected)
                    .opacity(strip.link == .connected ? 1 : 0.45)
                }

                // Raw Hex Sender
                section("Raw hex packet (characteristic FFF3)") {
                    VStack(spacing: 12) {
                        TextField("7e 00 04 01 00 00 00 00 ef", text: $rawHex)
                            .font(.system(size: 13.5, design: .monospaced))
                            .foregroundStyle(DS.Colors.ink)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                            .background(DS.Colors.well, in: RoundedRectangle(cornerRadius: DS.Radius.action, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: DS.Radius.action, style: .continuous)
                                    .strokeBorder(DS.Colors.hair, lineWidth: 1)
                            }

                        Button("Send raw bytes") {
                            if let bytes = parseHex(rawHex) {
                                strip.sendRawPacket(bytes)
                                statusBanner = "Sent \(bytes.count) raw bytes."
                            } else {
                                statusBanner = "Invalid hex string — use space-separated bytes like 7e 00 04 01 00 00 00 00 ef."
                            }
                        }
                        .buttonStyle(DSPrimaryButtonStyle())
                        .disabled(strip.link != .connected)
                    }
                    .padding(14)
                }

                // Live Packet Log
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        DSEyebrow(title: "Live packet log")
                        Spacer()
                        if !strip.packetLog.isEmpty {
                            Button("Clear") { strip.clearPacketLog() }
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundStyle(DS.Colors.inkMuted)
                        }
                    }
                    .padding(.horizontal, 4)

                    VStack(alignment: .leading, spacing: 0) {
                        if strip.packetLog.isEmpty {
                            Text("No packets sent in this session yet.")
                                .font(.subheadline)
                                .foregroundStyle(DS.Colors.inkMuted)
                                .padding(16)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        } else {
                            ForEach(Array(strip.packetLog.enumerated()), id: \.element.id) { index, entry in
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(entry.summary)
                                            .font(DS.Font.rowLabel(13))
                                            .foregroundStyle(DS.Colors.ink)
                                        Spacer()
                                        Text(entry.date, style: .time)
                                            .font(DS.Font.rowMetric(11.5))
                                            .foregroundStyle(DS.Colors.inkFaint)
                                    }
                                    Text(entry.hex)
                                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                                        .foregroundStyle(DS.Colors.greenLift)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 11)

                                if index < strip.packetLog.count - 1 {
                                    rowDivider
                                }
                            }
                        }
                    }
                    .topLitCard(radius: DS.Radius.card)
                }
            }
            .padding(20)
        }
        .background(DS.Colors.ground.ignoresSafeArea())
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

    private func telemetryRow(_ label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(DS.Font.rowLabel(14))
                .foregroundStyle(DS.Colors.ink)
            Spacer()
            Text(value)
                .font(DS.Font.rowMetric(13.5))
                .foregroundStyle(DS.Colors.inkMuted)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var rowDivider: some View {
        Rectangle()
            .fill(DS.Colors.hairSoft)
            .frame(height: 1)
            .padding(.leading, 16)
    }

    private func quickTest(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
            .foregroundStyle(DS.Colors.ink)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background(DS.Colors.well, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(DS.Colors.hair, lineWidth: 1)
            }
            .buttonStyle(PressStyle())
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
