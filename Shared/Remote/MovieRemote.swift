import CryptoKit
import Foundation
import Network
import os

/// Shared movie/audio configuration exchanged between Mac and iPhone so Movie Mode can be tuned from the couch.
struct MovieSettingsPayload: Codable, Equatable, Sendable {
    enum Reaction: String, Codable, CaseIterable, Sendable { case gentle, adaptive, quick }
    enum Ending: String, Codable, CaseIterable, Sendable { case previous, softWhite, off }
    enum SamplingZone: String, Codable, CaseIterable, Sendable { case fullFrame, edges }

    var brightness: Int?
    var intensity: Int?
    var brightnessFloor: Int?
    var reaction: Reaction?
    var ending: Ending?
    var samplingZone: SamplingZone?
    var displayID: UInt32?
    var isAudioReactive: Bool?
}

struct RemoteDisplay: Codable, Equatable, Identifiable, Hashable, Sendable {
    let id: UInt32
    let name: String
}

/// Commands relayed from the iPhone over Wi-Fi to the Mac when the iPhone is out of Bluetooth range,
/// or when starting Mac-hosted organic scenes and sleep timers.
enum RelayLightCommand: Codable, Equatable, Sendable {
    case power(Bool)
    case colour(RGB)
    case brightness(Int)
    case effect(UInt8)
    case effectSpeed(Int)
    case scene(AmbientScene)
    case look(Look)
    case sleepTimer(minutes: Int)
    case cancelSleepTimer
}

/// Shared settings synced between iPhone and Mac over the signed LAN link.
struct SyncConfigPayload: Codable, Equatable, Sendable {
    var solarLocation: SolarLocation?
    var calibration: RGBCalibration?
    var swapGreenBlue: Bool?
    var circadianEnabled: Bool?
    var showFollowSun: Bool? = nil
    var quickColours: [RGB]? = nil
}

/// How the iPhone app asks the Mac app to change movie mode, relay light commands, or sync data over LAN.
/// Each request is signed with a key the iPhone made, and the Mac only obeys keys its owner approved.
struct MovieRequest: Codable, Sendable {
    enum Action: String, Codable, Sendable {
        case on, off, status, automations
        case presets, movieSettings, lightCommand, syncConfig
    }

    let action: Action
    /// Action-specific JSON payload.
    let payload: Data?
    let deviceName: String
    let sentAt: Date
    let publicKey: Data
    let signature: Data

    init(_ action: Action, payload: Data? = nil, deviceName: String, key: Curve25519.Signing.PrivateKey, sentAt: Date = .now) throws {
        self.action = action
        self.payload = payload
        self.deviceName = deviceName
        self.sentAt = sentAt
        publicKey = key.publicKey.rawRepresentation
        signature = try key.signature(for: Self.signedBytes(action, payload, deviceName, sentAt))
    }

    /// True if the holder of `publicKey` really made this request.
    var isAuthentic: Bool {
        guard let key = try? Curve25519.Signing.PublicKey(rawRepresentation: publicKey) else { return false }
        return key.isValidSignature(signature, for: Self.signedBytes(action, payload, deviceName, sentAt))
    }

    private static func signedBytes(_ action: Action, _ payload: Data?, _ name: String, _ date: Date) -> Data {
        let digest = SHA256.hash(data: payload ?? Data()).map { String(format: "%02x", $0) }.joined()
        return Data("lumi|\(action.rawValue)|\(digest)|\(date.timeIntervalSinceReferenceDate.bitPattern)|\(name)".utf8)
    }
}

struct MovieReply: Codable, Equatable, Sendable {
    enum Status: String, Codable, Sendable {
        /// Whether movie mode is on.
        case on, off
        /// The Mac is asking its owner whether to allow this iPhone.
        case waitingForApproval
        case refused
        /// The Mac app isn't allowed to read the screen yet.
        case needsScreenPermission
    }

    var status: Status
    /// What the Mac last did to the strip, so the iPhone can show it.
    var light: LightState?
    var changedAt: Date?
    /// Live Movie Mode controls & telemetry returned to the iPhone.
    var movieSettings: MovieSettingsPayload?
    var liveColour: RGB?
    var displays: [RemoteDisplay]?
    var isScreenDark: Bool?
    var sleepTimerEndsAt: Date?
    var isAudioReactive: Bool?
}

enum MovieRemoteError: Error, Equatable {
    case macNotFound, localNetworkNotAllowed
}

enum MovieRemote {
    static let serviceType = "_lumi._tcp"
    static let maximumMessage = 256 * 1024

    /// Must be serial: Network framework callbacks can otherwise arrive out of order.
    private static let queue = DispatchQueue(label: "\(LumiConfiguration.bundleID).remote", qos: .userInitiated)

    static var parameters: NWParameters {
        let parameters = NWParameters.tcp
        // Also reach the Mac directly when the two aren't on the same Wi-Fi network.
        parameters.includePeerToPeer = true
        return parameters
    }

    static func findMac(timeout: Duration = .seconds(6)) async throws -> NWEndpoint {
        let browser = NWBrowser(for: .bonjour(type: serviceType, domain: nil), using: parameters)
        defer { browser.cancel() }
        return try await firstResult(within: timeout) { finish in
            browser.browseResultsChangedHandler = { results, _ in
                if let mac = results.first { finish(.success(mac.endpoint)) }
            }
            browser.stateUpdateHandler = { state in
                switch state {
                case .waiting(let error), .failed(let error):
                    if case .dns(let code) = error, code == DNSServiceErrorType(kDNSServiceErr_PolicyDenied) {
                        finish(.failure(MovieRemoteError.localNetworkNotAllowed))
                    }
                default: break
                }
            }
            browser.start(queue: queue)
        }
    }

    static func send(_ request: MovieRequest, to mac: NWEndpoint, timeout: Duration = .seconds(10)) async throws -> MovieReply {
        let message = try JSONEncoder().encode(request)
        let connection = NWConnection(to: mac, using: parameters)
        defer { connection.cancel() }
        let answer: Data = try await firstResult(within: timeout) { finish in
            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    send(message, over: connection)
                    receiveMessage(from: connection) { data in
                        finish(data.map(Result.success) ?? .failure(MovieRemoteError.macNotFound))
                    }
                case .failed:
                    finish(.failure(MovieRemoteError.macNotFound))
                default: break
                }
            }
            connection.start(queue: queue)
        }
        return try JSONDecoder().decode(MovieReply.self, from: answer)
    }

    /// Messages are one line of JSON. Ending them with a newline, not by closing the connection,
    /// matters: once both sides close, the system can report a failure before the last data is delivered.
    static func send(_ message: Data, over connection: NWConnection) {
        connection.send(content: message + [newline], completion: .idempotent)
    }

    /// Gives the next message, or nil if the connection ends first or the message is too long.
    static func receiveMessage(from connection: NWConnection, soFar: Data = Data(), then: @escaping @Sendable (Data?) -> Void) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: maximumMessage) { data, _, isComplete, error in
            let all = soFar + (data ?? Data())
            if let end = all.firstIndex(of: newline) {
                then(all[..<end])
            } else if all.count > maximumMessage || isComplete || error != nil {
                then(nil)
            } else {
                receiveMessage(from: connection, soFar: all, then: then)
            }
        }
    }

    private static let newline = UInt8(ascii: "\n")

    /// Bridges callbacks to async: the first result wins, and none in time means the Mac wasn't found.
    private static func firstResult<T: Sendable>(
        within timeout: Duration, _ begin: (@escaping @Sendable (Result<T, Error>) -> Void) -> Void
    ) async throws -> T {
        let waiting = OSAllocatedUnfairLock<CheckedContinuation<T, Error>?>(initialState: nil)
        return try await withCheckedThrowingContinuation { continuation in
            waiting.withLock { $0 = continuation }
            let finish: @Sendable (Result<T, Error>) -> Void = { result in
                let continuation = waiting.withLock { current in
                    defer { current = nil }
                    return current
                }
                continuation?.resume(with: result)
            }
            begin(finish)
            Task {
                try? await Task.sleep(for: timeout)
                finish(.failure(MovieRemoteError.macNotFound))
            }
        }
    }
}
