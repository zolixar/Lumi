import Foundation

/// A saved city/coordinates used for offline sunrise, sunset, and circadian lighting calculations.
struct SolarLocation: Codable, Equatable, Hashable, Sendable {
    var name: String
    var latitude: Double
    var longitude: Double

    static let presets: [SolarLocation] = [
        SolarLocation(name: "London", latitude: 51.5072, longitude: -0.1276),
        SolarLocation(name: "Paris", latitude: 48.8566, longitude: 2.3522),
        SolarLocation(name: "Tunis", latitude: 36.8065, longitude: 10.1815),
        SolarLocation(name: "Riyadh", latitude: 24.7136, longitude: 46.6753),
        SolarLocation(name: "Dubai", latitude: 25.2048, longitude: 55.2708),
        SolarLocation(name: "New York", latitude: 40.7128, longitude: -74.0060),
        SolarLocation(name: "San Francisco", latitude: 37.7749, longitude: -122.4194),
        SolarLocation(name: "Tokyo", latitude: 35.6762, longitude: 139.6503),
        SolarLocation(name: "Berlin", latitude: 52.5200, longitude: 13.4050),
        SolarLocation(name: "Sydney", latitude: -33.8688, longitude: 151.2093),
    ]

    private static let key = "solarLocation"
    private static var sharedDefaults: UserDefaults? { LumiConfiguration.sharedDefaults }

    static func load(from defaults: UserDefaults = .standard) -> SolarLocation? {
        let data = defaults.data(forKey: key) ?? sharedDefaults?.data(forKey: key)
        return data.flatMap { try? JSONDecoder().decode(SolarLocation.self, from: $0) }
    }

    static func save(_ location: SolarLocation?, to defaults: UserDefaults = .standard) {
        if let location, let data = try? JSONEncoder().encode(location) {
            defaults.set(data, forKey: key)
            sharedDefaults?.set(data, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
            sharedDefaults?.removeObject(forKey: key)
        }
    }
}

/// Offline NOAA astronomical sunrise/sunset calculation (accurate to ~1-2 minutes, zero network needed).
enum SolarTime {
    /// Minutes after local midnight for sunrise on `date`, or nil near polar day/night.
    static func sunrise(on date: Date, latitude: Double, longitude: Double, calendar: Calendar = .current) -> Int? {
        solarEvent(isSunrise: true, on: date, latitude: latitude, longitude: longitude, calendar: calendar)
    }

    /// Minutes after local midnight for sunset on `date`, or nil near polar day/night.
    static func sunset(on date: Date, latitude: Double, longitude: Double, calendar: Calendar = .current) -> Int? {
        solarEvent(isSunrise: false, on: date, latitude: latitude, longitude: longitude, calendar: calendar)
    }

    private static func solarEvent(isSunrise: Bool, on date: Date, latitude: Double, longitude: Double, calendar: Calendar) -> Int? {
        guard let dayOfYear = calendar.ordinality(of: .day, in: .year, for: date) else { return nil }
        let rad = Double.pi / 180.0
        let deg = 180.0 / Double.pi

        // Fractional year in radians (NOAA approximation at local noon)
        let gamma = (2.0 * .pi / 365.0) * (Double(dayOfYear - 1))

        // Equation of time (minutes)
        let eqTime = 229.18 * (
            0.000075
            + 0.001868 * cos(gamma)
            - 0.032077 * sin(gamma)
            - 0.014615 * cos(2 * gamma)
            - 0.040849 * sin(2 * gamma)
        )

        // Solar declination angle (radians)
        let decl = 0.006918
            - 0.399912 * cos(gamma)
            + 0.070257 * sin(gamma)
            - 0.006758 * cos(2 * gamma)
            + 0.000907 * sin(2 * gamma)
            - 0.002697 * cos(3 * gamma)
            + 0.001480 * sin(3 * gamma)

        // Official zenith 90.833 deg accounts for atmospheric refraction & solar radius
        let latRad = latitude * rad
        let cosHA = (cos(90.833 * rad) / (cos(latRad) * cos(decl))) - tan(latRad) * tan(decl)
        guard cosHA >= -1.0, cosHA <= 1.0 else { return nil }

        let haDeg = acos(cosHA) * deg
        let tzOffsetMinutes = Double(calendar.timeZone.secondsFromGMT(for: date)) / 60.0

        // NOAA formula for UTC minutes: 720 - 4*(lon ± ha) - eqTime
        let utcMinutes = 720.0 - 4.0 * (longitude + (isSunrise ? haDeg : -haDeg)) - eqTime
        let localMinutes = utcMinutes + tzOffsetMinutes
        let wrapped = Int(localMinutes.rounded()) % (24 * 60)
        return wrapped < 0 ? wrapped + 24 * 60 : wrapped
    }
}

/// Computes a smooth "Follow the Sun" look (Kelvin temperature + brightness) for any moment of the day.
enum CircadianLighting {
    struct Reading: Equatable, Sendable {
        let kelvin: Int
        let brightness: Int
        let phase: String
        let look: Look
    }

    static func reading(at date: Date = .now, location: SolarLocation? = SolarLocation.load(), calendar: Calendar = .current) -> Reading {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        let minute = Double((parts.hour ?? 12) * 60 + (parts.minute ?? 0))

        let sunrise = Double(location.flatMap { SolarTime.sunrise(on: date, latitude: $0.latitude, longitude: $0.longitude, calendar: calendar) } ?? 7 * 60)
        let sunset = Double(location.flatMap { SolarTime.sunset(on: date, latitude: $0.latitude, longitude: $0.longitude, calendar: calendar) } ?? 19 * 60)
        let midday = (sunrise + sunset) / 2.0

        let kelvin: Double
        let brightness: Double
        let phase: String

        if minute < sunrise - 45 {
            kelvin = 2000
            brightness = 20
            phase = "Night"
        } else if minute < sunrise + 75 {
            let t = smoothstep(sunrise - 45, sunrise + 75, minute)
            kelvin = lerp(2000, 5600, t)
            brightness = lerp(25, 92, t)
            phase = "Sunrise"
        } else if minute < midday + 120 {
            let t = smoothstep(sunrise + 75, midday, minute)
            kelvin = lerp(5600, 6500, t)
            brightness = 100
            phase = "Daylight"
        } else if minute < sunset - 30 {
            let t = smoothstep(midday + 120, sunset - 30, minute)
            kelvin = lerp(6500, 4200, t)
            brightness = lerp(100, 88, t)
            phase = "Afternoon"
        } else if minute < sunset + 90 {
            let t = smoothstep(sunset - 30, sunset + 90, minute)
            kelvin = lerp(4200, 2600, t)
            brightness = lerp(88, 55, t)
            phase = "Sunset"
        } else if minute < sunset + 210 {
            let t = smoothstep(sunset + 90, sunset + 210, minute)
            kelvin = lerp(2600, 2000, t)
            brightness = lerp(55, 25, t)
            phase = "Evening"
        } else {
            kelvin = 1950
            brightness = 18
            phase = "Night"
        }

        let k = Int(kelvin.rounded())
        let b = Int(brightness.rounded())
        return Reading(kelvin: k, brightness: b, phase: phase, look: .colour(RGB(kelvin: Double(k)), brightness: b))
    }

    private static func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }

    private static func smoothstep(_ edge0: Double, _ edge1: Double, _ x: Double) -> Double {
        guard edge1 > edge0 else { return x >= edge1 ? 1 : 0 }
        let t = min(max((x - edge0) / (edge1 - edge0), 0), 1)
        return t * t * (3 - 2 * t)
    }
}
