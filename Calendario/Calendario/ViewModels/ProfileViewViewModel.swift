//
//  ProfileViewModel.swift
//  Calendario
//
//  Created by Yaroslav on 8/10/25.
//

import Foundation

@MainActor
final class ProfileViewViewModel: ObservableObject {
    @Published private(set) var countries: [HolidayCountry] = []
    @Published private(set) var isLoadingCountries = false
    @Published private(set) var countriesError: String?
    @Published private(set) var cacheStats = LocalCache.Stats(calendars: 0, events: 0, holidays: 0)

    private let holidays: HolidayRepository
    private let cache: LocalCache

    init(holidays: HolidayRepository? = nil, cache: LocalCache? = nil) {
        self.holidays = holidays ?? .shared
        self.cache = cache ?? .shared
    }

    func loadCountries() async {
        guard countries.isEmpty, !isLoadingCountries else { return }
        isLoadingCountries = true
        defer { isLoadingCountries = false }
        do {
            countries = try await holidays.countries()
            countriesError = nil
        } catch {
            countriesError = error.localizedDescription
        }
    }

    func refreshStats() {
        cacheStats = cache.stats()
    }

    func country(for code: String) -> HolidayCountry? {
        countries.first { $0.countryCode == code }
    }
}
