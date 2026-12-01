//
//  Preferences.swift
//  Calendario
//
//  Small per-device settings live in UserDefaults (via @AppStorage);
//  structured, queryable data lives in Core Data.
//

import Foundation

enum Preferences {
    static let holidayCountryKey = "prefs.holidayCountry"
    static let showHolidaysKey = "prefs.showHolidays"
    static let calendarModeKey = "prefs.calendarMode"

    /// Defaults to the device region, e.g. "US" or "DE".
    static var defaultCountryCode: String {
        Locale.current.region?.identifier ?? "US"
    }
}
