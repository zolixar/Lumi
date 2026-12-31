import Foundation

/// A saved city/coordinates used for offline sunrise, sunset, and circadian lighting calculations.
struct SolarLocation: Codable, Equatable, Hashable, Sendable {
    var name: String
    var latitude: Double
    var longitude: Double

    static let presets: [SolarLocation] = cities.map(\.location)

    /// Sunrise and sunset need a place on Earth. Until one is chosen, this one is used, and the screens that use it say so.
    static let fallback = presets[0]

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

extension SolarLocation {
    struct City: Identifiable, Hashable, Sendable {
        let location: SolarLocation
        let country: String
        var id: String { "\(location.name), \(country)" }

        /// Finds "sao paulo" in São Paulo, and every city of a country.
        func matches(_ search: String) -> Bool {
            let words = search.trimmingCharacters(in: .whitespaces)
            return words.isEmpty || id.range(of: words, options: [.caseInsensitive, .diacriticInsensitive]) != nil
        }
    }

    /// From typed coordinates, or nil if they aren't on Earth. Accepts a decimal comma.
    init?(latitude: String, longitude: String) {
        func number(_ text: String) -> Double? {
            Double(text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".").replacingOccurrences(of: "−", with: "-"))
        }
        guard let lat = number(latitude), let lon = number(longitude), abs(lat) <= 90, abs(lon) <= 180 else { return nil }
        self.init(name: String(format: "%.2f, %.2f", lat, lon), latitude: lat, longitude: lon)
    }

    static let cities: [City] = table.map { name, country, latitude, longitude in
        City(location: SolarLocation(name: name, latitude: latitude, longitude: longitude), country: country)
    }

    private static let table: [(String, String, Double, Double)] = [
        ("London", "United Kingdom", 51.5072, -0.1276),
        ("Paris", "France", 48.8566, 2.3522),
        ("Tunis", "Tunisia", 36.8065, 10.1815),
        ("Riyadh", "Saudi Arabia", 24.7136, 46.6753),
        ("Dubai", "United Arab Emirates", 25.2048, 55.2708),
        ("New York", "United States", 40.7128, -74.0060),
        ("San Francisco", "United States", 37.7749, -122.4194),
        ("Tokyo", "Japan", 35.6762, 139.6503),
        ("Berlin", "Germany", 52.5200, 13.4050),
        ("Sydney", "Australia", -33.8688, 151.2093),
        ("Abu Dhabi", "United Arab Emirates", 24.4539, 54.3773),
        ("Accra", "Ghana", 5.6037, -0.1870),
        ("Algiers", "Algeria", 36.7538, 3.0588),
        ("Amman", "Jordan", 31.9539, 35.9106),
        ("Amsterdam", "Netherlands", 52.3676, 4.9041),
        ("Anchorage", "United States", 61.2181, -149.9003),
        ("Athens", "Greece", 37.9838, 23.7275),
        ("Auckland", "New Zealand", -36.8509, 174.7645),
        ("Azores (Ponta Delgada)", "Portugal", 37.7412, -25.6756),
        ("Baghdad", "Iraq", 33.3152, 44.3661),
        ("Bangkok", "Thailand", 13.7563, 100.5018),
        ("Beijing", "China", 39.9042, 116.4074),
        ("Beirut", "Lebanon", 33.8938, 35.5018),
        ("Bogotá", "Colombia", 4.7110, -74.0721),
        ("Brussels", "Belgium", 50.8503, 4.3517),
        ("Buenos Aires", "Argentina", -34.6037, -58.3816),
        ("Cairo", "Egypt", 30.0444, 31.2357),
        ("Cape Town", "South Africa", -33.9249, 18.4241),
        ("Casablanca", "Morocco", 33.5731, -7.5898),
        ("Chicago", "United States", 41.8781, -87.6298),
        ("Copenhagen", "Denmark", 55.6761, 12.5683),
        ("Delhi", "India", 28.6139, 77.2090),
        ("Denver", "United States", 39.7392, -104.9903),
        ("Dhaka", "Bangladesh", 23.8103, 90.4125),
        ("Doha", "Qatar", 25.2854, 51.5310),
        ("Dublin", "Ireland", 53.3498, -6.2603),
        ("Halifax", "Canada", 44.6488, -63.5752),
        ("Helsinki", "Finland", 60.1699, 24.9384),
        ("Hong Kong", "China", 22.3193, 114.1694),
        ("Honolulu", "United States", 21.3069, -157.8583),
        ("Istanbul", "Türkiye", 41.0082, 28.9784),
        ("Jakarta", "Indonesia", -6.2088, 106.8456),
        ("Jeddah", "Saudi Arabia", 21.4858, 39.1925),
        ("Johannesburg", "South Africa", -26.2041, 28.0473),
        ("Karachi", "Pakistan", 24.8607, 67.0011),
        ("Kathmandu", "Nepal", 27.7172, 85.3240),
        ("Kuwait City", "Kuwait", 29.3759, 47.9774),
        ("Lagos", "Nigeria", 6.5244, 3.3792),
        ("Lima", "Peru", -12.0464, -77.0428),
        ("Lisbon", "Portugal", 38.7223, -9.1393),
        ("Los Angeles", "United States", 34.0522, -118.2437),
        ("Madrid", "Spain", 40.4168, -3.7038),
        ("Manama", "Bahrain", 26.2285, 50.5860),
        ("Manila", "Philippines", 14.5995, 120.9842),
        ("Melbourne", "Australia", -37.8136, 144.9631),
        ("Mexico City", "Mexico", 19.4326, -99.1332),
        ("Montreal", "Canada", 45.5017, -73.5673),
        ("Moscow", "Russia", 55.7558, 37.6173),
        ("Mumbai", "India", 19.0760, 72.8777),
        ("Muscat", "Oman", 23.5880, 58.3829),
        ("Nairobi", "Kenya", -1.2921, 36.8219),
        ("Noumea", "New Caledonia", -22.2558, 166.4505),
        ("Oslo", "Norway", 59.9139, 10.7522),
        ("Perth", "Australia", -31.9523, 115.8613),
        ("Rome", "Italy", 41.9028, 12.4964),
        ("Santiago", "Chile", -33.4489, -70.6693),
        ("São Paulo", "Brazil", -23.5505, -46.6333),
        ("Seoul", "South Korea", 37.5665, 126.9780),
        ("Singapore", "Singapore", 1.3521, 103.8198),
        ("Stockholm", "Sweden", 59.3293, 18.0686),
        ("Suva", "Fiji", -18.1248, 178.4501),
        ("Tashkent", "Uzbekistan", 41.2995, 69.2401),
        ("Tehran", "Iran", 35.6892, 51.3890),
        ("Toronto", "Canada", 43.6532, -79.3832),
        ("Tripoli", "Libya", 32.8872, 13.1913),
        ("Vancouver", "Canada", 49.2827, -123.1207),
        ("Vienna", "Austria", 48.2082, 16.3738),
        ("Warsaw", "Poland", 52.2297, 21.0122),
        ("Yangon", "Myanmar", 16.8409, 96.1735),
        ("Zurich", "Switzerland", 47.3769, 8.5417),
    ]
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
