import Foundation

/// Coarse map origin from OS time-zone metadata, with region fallback.
/// This is an approximation, not device geolocation: no GPS, Wi-Fi scan,
/// address lookup, network request, or precise-location history is involved.
struct OfflineMapLocation: Equatable {
    let countryCode: String
    let latitude: Double
    let longitude: Double

    static let current: OfflineMapLocation? = {
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: "/usr/share/zoneinfo/zone.tab")),
              data.count <= 128 * 1024, let table = String(data: data, encoding: .utf8) else { return nil }
        let region = (Locale.current as NSLocale).object(forKey: .countryCode) as? String
        let zone = TimeZone.current.identifier
        let canonical = URL(fileURLWithPath: "/usr/share/zoneinfo").appendingPathComponent(zone)
            .resolvingSymlinksInPath().path.components(separatedBy: "/zoneinfo/").last
        return resolve(timeZone: zone, region: region, table: table, canonicalTimeZone: canonical)
    }()

    static func resolve(timeZone: String, region: String?, table: String, canonicalTimeZone: String? = nil) -> OfflineMapLocation? {
        let rows = table.split(separator: "\n").compactMap { row -> (String, String, String)? in
            guard !row.hasPrefix("#") else { return nil }
            let fields = row.split(separator: "\t", omittingEmptySubsequences: false)
            guard fields.count >= 3 else { return nil }
            return (String(fields[0]), String(fields[1]), String(fields[2]))
        }
        // TZDB links are common on older systems; formatting region is only
        // a fallback after all zone spellings have been checked.
        let aliases = ["Asia/Calcutta": "Asia/Kolkata", "Europe/Kiev": "Europe/Kyiv",
            "US/Eastern": "America/New_York", "US/Central": "America/Chicago",
            "US/Mountain": "America/Denver", "US/Pacific": "America/Los_Angeles",
            "Canada/Eastern": "America/Toronto", "GB": "Europe/London"]
        let identifiers = [timeZone, canonicalTimeZone, aliases[timeZone]].compactMap { $0 }
        guard let row = identifiers.lazy.compactMap({ zone in rows.first { (aliases[$0.2] ?? $0.2) == (aliases[zone] ?? zone) } }).first
                ?? rows.first(where: { $0.0.split(separator: ",").contains(Substring(region ?? "")) }),
              let split = row.1.dropFirst().firstIndex(where: { $0 == "+" || $0 == "-" }),
              let latitude = coordinate(String(row.1[..<split]), degrees: 2),
              let longitude = coordinate(String(row.1[split...]), degrees: 3),
              abs(latitude) <= 90, abs(longitude) <= 180 else { return nil }
        return Self(countryCode: String(row.0.split(separator: ",").first ?? ""), latitude: latitude, longitude: longitude)
    }

    private static func coordinate(_ value: String, degrees: Int) -> Double? {
        let digits = Array(value.dropFirst())
        guard value.first == "+" || value.first == "-",
              digits.count == degrees + 2 || digits.count == degrees + 4,
              digits.allSatisfy({ $0.isASCII && $0.isNumber }),
              let d = Double(String(digits.prefix(degrees))),
              let m = Double(String(digits.dropFirst(degrees).prefix(2))), m < 60 else { return nil }
        let seconds = digits.count == degrees + 4 ? Double(String(digits.suffix(2))) ?? 60 : 0
        guard seconds < 60 else { return nil }
        return (d + m / 60 + seconds / 3600) * (value.first == "-" ? -1 : 1)
    }
}
