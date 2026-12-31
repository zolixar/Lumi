import CoreLocation
import Foundation
import CoreTransferable
import Observation
import UniformTypeIdentifiers

/// Portable snapshot of user-created modes, automations, calibration, and solar location for backup/restore.
struct LumiBackup: Codable, Sendable {
    var version = 3
    var exportedAt = Date.now
    var presets: [Preset]
    var automations: [Automation]
    var calibration: RGBCalibration
    var swapGreenBlue: Bool
    var solarLocation: SolarLocation?
    var quickColours: [RGB]? = nil

    @MainActor
    static func current() -> LumiBackup {
        LumiBackup(
            presets: PresetStore.shared.presets,
            automations: AutomationStore.shared.automations,
            calibration: StripController.shared.calibration,
            swapGreenBlue: StripController.shared.swapGreenBlue,
            solarLocation: SolarLocation.load(),
            quickColours: QuickColourStore.shared.colours
        )
    }

    @MainActor
    func restore() {
        PresetStore.shared.replaceAll(presets)
        AutomationStore.shared.replaceAll(automations)
        StripController.shared.calibration = calibration
        StripController.shared.swapGreenBlue = swapGreenBlue
        SolarLocation.save(solarLocation)
        if let quickColours, !quickColours.isEmpty {
            QuickColourStore.shared.replaceAll(quickColours)
        }
        WidgetBridge.publish()
        Task { await MacLink.shared.syncAllQuietly() }
    }

    static func encode(_ backup: LumiBackup) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(backup)
    }

    static func decode(_ data: Data) throws -> LumiBackup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(LumiBackup.self, from: data)
    }
}

/// Sharing makes the JSON only when it is asked for.
extension LumiBackup: Transferable {
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(contentType: .json) { try encode($0) } importing: { try decode($0) }
            .suggestedFileName("Lumi-Backup.json")
    }
}

/// Optional one-shot location lookup to fill in SolarLocation without ever tracking in the background.
@MainActor @Observable
final class OneShotLocationHelper: NSObject, @preconcurrency CLLocationManagerDelegate {
    private(set) var isLocating = false
    private(set) var errorMessage: String?

    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored private var onFound: ((SolarLocation) -> Void)?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyThreeKilometers
    }

    func requestCurrentLocation(completion: @escaping (SolarLocation) -> Void) {
        errorMessage = nil
        onFound = completion
        isLocating = true
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        default:
            isLocating = false
            errorMessage = "Location access is off. Pick a city below or allow Location in Settings."
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard isLocating else { return }
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        case .denied, .restricted:
            isLocating = false
            errorMessage = "Location access wasn’t allowed. Pick a nearby city below instead."
        default:
            break
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        isLocating = false
        let solar = SolarLocation(name: "Current location", latitude: loc.coordinate.latitude, longitude: loc.coordinate.longitude)
        onFound?(solar)
        onFound = nil
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        isLocating = false
        errorMessage = "Couldn’t read your location. Pick a nearby city below instead."
        onFound = nil
    }
}
