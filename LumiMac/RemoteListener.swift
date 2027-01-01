import Foundation
import Network
import os

/// Listens for requests from approved iPhones.
@MainActor
final class RemoteListener {
    /// Asks the Mac's owner about a new iPhone, then calls back with the answer.
    typealias AskOwner = (_ deviceName: String, _ answer: @escaping @MainActor (Bool) -> Void) -> Void

    private let defaults: UserDefaults
    private let askOwner: AskOwner
    private let perform: (MovieRequest) async -> MovieReply
    private let currentState: () -> MovieReply
    private let log = Logger(subsystem: LumiConfiguration.bundleID, category: "remote")

    private var listener: NWListener?
    private var isAsking = false
    private var quietUntil = Date.distantPast
    /// The newest request carried out, for each iPhone and kind of change.
    private var newest: [Data: [Subject: Date]] = [:]
    /// Every recent request, so that none is carried out twice.
    private var seen: [Data: Set<Date>] = [:]

    /// Requests about the same thing, where a late one must not undo a newer one.
    private enum Subject: Hashable { case lights, other(MovieRequest.Action) }

    private static let approvedKey = "approvedPhones"
    /// Old requests are ignored, so a recorded one can't be replayed later.
    private static let maximumAge: TimeInterval = 30

    init(defaults: UserDefaults = .standard, askOwner: @escaping AskOwner,
         perform: @escaping (MovieRequest) async -> MovieReply, currentState: @escaping () -> MovieReply) {
        self.defaults = defaults
        self.askOwner = askOwner
        self.perform = perform
        self.currentState = currentState
    }

    var port: NWEndpoint.Port? { listener?.port }

    var approvedPhones: [String: String] {
        get { defaults.dictionary(forKey: Self.approvedKey) as? [String: String] ?? [:] }
        set { defaults.set(newValue, forKey: Self.approvedKey) }
    }

    func start() {
        do {
            let listener = try NWListener(using: MovieRemote.parameters)
            listener.service = NWListener.Service(type: MovieRemote.serviceType)
            listener.newConnectionHandler = { [weak self] connection in
                Task { @MainActor in self?.accept(connection) }
            }
            listener.stateUpdateHandler = { [weak self] state in
                Task { @MainActor in self?.changed(to: state) }
            }
            listener.start(queue: .main)
            self.listener = listener
        } catch {
            log.error("can't listen: \(error, privacy: .public)")
        }
    }

    private func changed(to state: NWListener.State) {
        log.notice("listener \(String(describing: state), privacy: .public)")
        guard case .failed = state else { return }
        listener?.cancel()
        listener = nil
        Task {
            try? await Task.sleep(for: .seconds(3))
            if listener == nil { start() }
        }
    }

    private func accept(_ connection: NWConnection) {
        connection.start(queue: .main)
        MovieRemote.receiveMessage(from: connection) { [weak self] data in
            Task { @MainActor in
                guard let self, let data, let request = try? JSONDecoder().decode(MovieRequest.self, from: data) else {
                    connection.cancel()
                    return
                }
                let reply = await self.answer(request)
                guard let message = try? JSONEncoder().encode(reply) else { return }
                self.log.notice("\(request.action.rawValue, privacy: .public) -> \(reply.status.rawValue, privacy: .public)")
                // The iPhone hangs up once it has the whole reply. Closing here could cut the reply off.
                MovieRemote.send(message, over: connection)
            }
        }
        // Also clears out connections whose other end went quiet.
        Task {
            try? await Task.sleep(for: .seconds(15))
            connection.cancel()
        }
    }

    func answer(_ request: MovieRequest, now: Date = .now) async -> MovieReply {
        guard request.isAuthentic, abs(now.timeIntervalSince(request.sentAt)) < Self.maximumAge else { return MovieReply(status: .refused) }
        let phone = request.publicKey, key = phone.base64EncodedString()
        guard approvedPhones[key] != nil else { return ask(about: request, key: key, now: now) }

        // An iPhone signs every request anew, so the same one again is a recording.
        var recent = (seen[phone] ?? []).filter { now.timeIntervalSince($0) < Self.maximumAge }
        guard recent.insert(request.sentAt).inserted else { return MovieReply(status: .refused) }
        seen[phone] = recent

        // Each request has its own connection, so one can overtake another. The late one is out of date but not suspicious:
        // refusing it would make the iPhone think it is no longer allowed.
        let subject: Subject = switch request.action {
        case .on, .off, .lightCommand: .lights
        default: .other(request.action)
        }
        guard request.sentAt > newest[phone]?[subject] ?? .distantPast else { return currentState() }
        newest[phone, default: [:]][subject] = request.sentAt
        return await perform(request)
    }

    private func ask(about request: MovieRequest, key: String, now: Date) -> MovieReply {
        if isAsking { return MovieReply(status: .waitingForApproval) }
        // After a no, stay quiet for a while so nobody on the network can pester with prompts.
        let canPrompt: Bool = switch request.action {
        case .on, .automations, .presets, .lightCommand, .movieSettings, .syncConfig: true
        case .off, .status: false
        }
        guard now > quietUntil, canPrompt else { return MovieReply(status: .refused) }
        isAsking = true
        let name = String(request.deviceName.prefix(40))
        askOwner(name) { [weak self] allowed in
            guard let self else { return }
            isAsking = false
            if allowed {
                approvedPhones[key] = name
            } else {
                quietUntil = .now + 300
            }
        }
        return MovieReply(status: .waitingForApproval)
    }
}
