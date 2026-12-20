import CryptoKit
import Foundation
import Network
import Testing
@testable import LumiMac

@MainActor
struct RemoteTests {
    private final class Log { var actions: [MovieRequest.Action] = []; var asked = 0 }
    private let key = Curve25519.Signing.PrivateKey()
    private let log = Log()

    private func listener(allow: Bool) -> RemoteListener {
        let defaults = UserDefaults(suiteName: "lumi-test-\(UUID().uuidString)")!
        return RemoteListener(defaults: defaults, askOwner: { [log] _, answer in
            log.asked += 1
            answer(allow)
        }, perform: { [log] request in
            log.actions.append(request.action)
            return MovieReply(status: request.action == .off ? .off : .on)
        })
    }

    private func request(_ action: MovieRequest.Action, payload: Data? = nil, at date: Date = .now) throws -> MovieRequest {
        try MovieRequest(action, payload: payload, deviceName: "Test iPhone", key: key, sentAt: date)
    }

    @Test func newPhoneNeedsApprovalFirst() async throws {
        let listener = listener(allow: true)
        #expect(await listener.answer(try request(.on)).status == .waitingForApproval)
        #expect(log.actions.isEmpty)
        #expect(await listener.answer(try request(.on)).status == .on)
        #expect(await listener.answer(try request(.off)).status == .off)
        #expect(log.asked == 1 && log.actions == [.on, .off])
    }

    @Test func supportsRelayPresetsAndSettingsActions() async throws {
        let listener = listener(allow: true)
        _ = await listener.answer(try request(.on))
        let cmdPayload = try JSONEncoder().encode(RelayLightCommand.colour(RGB(255, 160, 75)))
        let presetPayload = try JSONEncoder().encode(Preset.builtIns)
        let settingsPayload = try JSONEncoder().encode(MovieSettingsPayload(brightness: 80, reaction: .adaptive, samplingZone: .edges))
        let configPayload = try JSONEncoder().encode(SyncConfigPayload(solarLocation: SolarLocation.presets[0], calibration: .identity))

        #expect(await listener.answer(try request(.lightCommand, payload: cmdPayload)).status == .on)
        #expect(await listener.answer(try request(.presets, payload: presetPayload)).status == .on)
        #expect(await listener.answer(try request(.movieSettings, payload: settingsPayload)).status == .on)
        #expect(await listener.answer(try request(.syncConfig, payload: configPayload)).status == .on)
        #expect(log.actions == [.lightCommand, .presets, .movieSettings, .syncConfig])
    }

    @Test func declinedPhoneIsRefusedAndNotAskedAgain() async throws {
        let listener = listener(allow: false)
        _ = await listener.answer(try request(.on))
        #expect(await listener.answer(try request(.on)).status == .refused)
        #expect(log.asked == 1 && log.actions.isEmpty)
    }

    @Test func replayedAndStaleRequestsAreRefused() async throws {
        let listener = listener(allow: true)
        _ = await listener.answer(try request(.on))
        let once = try request(.on)
        #expect(await listener.answer(once).status == .on)
        #expect(await listener.answer(once).status == .refused)
        #expect(await listener.answer(try request(.on, at: .now - 120)).status == .refused)
    }

    @Test func alteredRequestIsRefused() async throws {
        let listener = listener(allow: true)
        _ = await listener.answer(try request(.on))
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(try request(.off))) as! [String: Any]
        json["action"] = "on"
        let altered = try JSONDecoder().decode(MovieRequest.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(await listener.answer(altered).status == .refused)
        #expect(log.actions.isEmpty)
    }

    @Test func worksOverARealConnection() async throws {
        let listener = listener(allow: true)
        defer { withExtendedLifetime(listener) {} } // or ARC frees the server after its last mention
        listener.start()
        for _ in 0..<50 where (listener.port?.rawValue ?? 0) == 0 { try await Task.sleep(for: .milliseconds(50)) }
        let mac = NWEndpoint.hostPort(host: "127.0.0.1", port: try #require(listener.port))
        _ = try await MovieRemote.send(try request(.on), to: mac)
        // Many in a row, because an earlier version lost a reply now and then.
        for _ in 0..<30 {
            #expect(try await MovieRemote.send(try request(.on), to: mac).status == .on)
        }
        #expect(try await MovieRemote.send(try request(.off), to: mac).status == .off)
    }
}
