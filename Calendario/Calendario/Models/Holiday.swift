//
//  Holiday.swift
//  Calendario
//

import Foundation

/// A public holiday from the Nager.Date REST API (https://date.nager.at).
struct Holiday: Codable, Hashable, Identifiable {
    var date: Date
    var localName: String
    var name: String
    var countryCode: String

    var id: String { "\(countryCode)-\(Int(date.timeIntervalSince1970))-\(name)" }
}

/// A country the holiday API supports, used by the Profile picker.
struct HolidayCountry: Codable, Hashable, Identifiable {
    var countryCode: String
    var name: String

    var id: String { countryCode }

    var flag: String {
        countryCode.uppercased().unicodeScalars
            .compactMap { UnicodeScalar(127397 + $0.value) }
            .map(String.init)
            .joined()
    }
}
