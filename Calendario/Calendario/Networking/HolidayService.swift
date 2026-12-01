//
//  HolidayService.swift
//  Calendario
//
//  REST client for the public Nager.Date API (no key required):
//    GET https://date.nager.at/api/v3/PublicHolidays/{year}/{countryCode}
//    GET https://date.nager.at/api/v3/AvailableCountries
//

import Foundation

protocol HolidayProviding {
    func holidays(year: Int, countryCode: String) async throws -> [Holiday]
    func countries() async throws -> [HolidayCountry]
}

struct NagerHolidayService: HolidayProviding {
    static let baseURL = URL(string: "https://date.nager.at")!

    var client: HTTPClient = URLSessionHTTPClient.shared

    /// Holiday dates come back as "yyyy-MM-dd" in local calendar terms.
    static let decoder: JSONDecoder = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .formatted(formatter)
        return decoder
    }()

    func holidays(year: Int, countryCode: String) async throws -> [Holiday] {
        let endpoint = Endpoint<[Holiday]>(
            baseURL: Self.baseURL,
            path: "/api/v3/PublicHolidays/\(year)/\(countryCode.uppercased())",
            decoder: Self.decoder
        )
        do {
            return try await client.send(endpoint)
        } catch NetworkError.notFound {
            return []   // unsupported country
        } catch NetworkError.decoding(_) {
            return []   // the API answers 204 No Content for countries without data
        }
    }

    func countries() async throws -> [HolidayCountry] {
        let endpoint = Endpoint<[HolidayCountry]>(baseURL: Self.baseURL, path: "/api/v3/AvailableCountries")
        return try await client.send(endpoint)
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}

/// Cache-first access to holidays: Core Data answers if this country/year was
/// downloaded before, otherwise the REST API is called and the result cached.
@MainActor
final class HolidayRepository {
    static let shared = HolidayRepository()

    private let service: HolidayProviding
    private let cache: LocalCache

    init(service: HolidayProviding = NagerHolidayService(), cache: LocalCache? = nil) {
        self.service = service
        self.cache = cache ?? .shared
    }

    func holidays(year: Int, countryCode: String) async -> [Holiday] {
        if let cached = cache.holidays(year: year, countryCode: countryCode) {
            return cached
        }
        do {
            let fresh = try await service.holidays(year: year, countryCode: countryCode)
            cache.saveHolidays(fresh, year: year, countryCode: countryCode)
            return fresh
        } catch {
            print("Holiday fetch failed: \(error.localizedDescription)")
            return []
        }
    }

    func countries() async throws -> [HolidayCountry] {
        try await service.countries()
    }
}
