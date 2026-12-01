//
//  WeatherService.swift
//  Calendario
//
//  Forecast for an event's location using two Open-Meteo REST endpoints
//  (free, no key required):
//    1. GET https://geocoding-api.open-meteo.com/v1/search?name=…   (place → coordinates)
//    2. GET https://api.open-meteo.com/v1/forecast?latitude=…&daily=… (coordinates → forecast)
//

import Foundation

struct EventForecast: Equatable {
    var placeName: String
    var high: Double
    var low: Double
    var unit: String
    var precipitationChance: Int?
    var weatherCode: Int

    var symbol: String { WeatherCode.symbol(for: weatherCode) }
    var summary: String { WeatherCode.summary(for: weatherCode) }
}

protocol WeatherProviding {
    /// Returns `nil` when the place can't be found or the date is outside the forecast window.
    func forecast(for location: String, on date: Date) async throws -> EventForecast?
}

struct OpenMeteoWeatherService: WeatherProviding {
    static let geocodingURL = URL(string: "https://geocoding-api.open-meteo.com")!
    static let forecastURL = URL(string: "https://api.open-meteo.com")!
    /// Open-Meteo forecasts up to 16 days ahead.
    static let forecastWindowDays = 15

    var client: HTTPClient = URLSessionHTTPClient.shared

    func forecast(for location: String, on date: Date) async throws -> EventForecast? {
        let trimmed = location.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, Self.isInForecastWindow(date) else { return nil }
        guard let place = try await geocode(trimmed) else { return nil }

        let day = Self.dayFormatter.string(from: date)
        let usesFahrenheit = Locale.current.measurementSystem == .us
        let endpoint = Endpoint<ForecastResponse>(
            baseURL: Self.forecastURL,
            path: "/v1/forecast",
            queryItems: [
                URLQueryItem(name: "latitude", value: String(place.latitude)),
                URLQueryItem(name: "longitude", value: String(place.longitude)),
                URLQueryItem(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max"),
                URLQueryItem(name: "timezone", value: "auto"),
                URLQueryItem(name: "start_date", value: day),
                URLQueryItem(name: "end_date", value: day),
                URLQueryItem(name: "temperature_unit", value: usesFahrenheit ? "fahrenheit" : "celsius"),
            ]
        )
        let response = try await client.send(endpoint)
        guard let code = response.daily.weather_code.first ?? nil,
              let high = response.daily.temperature_2m_max.first ?? nil,
              let low = response.daily.temperature_2m_min.first ?? nil else { return nil }

        return EventForecast(
            placeName: place.displayName,
            high: high,
            low: low,
            unit: usesFahrenheit ? "°F" : "°C",
            precipitationChance: response.daily.precipitation_probability_max?.first ?? nil,
            weatherCode: code
        )
    }

    /// Tries the full text first, then the last comma-separated part
    /// ("Blue Bottle, Berlin" → "Berlin").
    private func geocode(_ text: String) async throws -> GeocodingResponse.Place? {
        var candidates = [text]
        if let last = text.split(separator: ",").last.map({ $0.trimmingCharacters(in: .whitespaces) }),
           !last.isEmpty, last != text {
            candidates.append(last)
        }
        for candidate in candidates {
            let endpoint = Endpoint<GeocodingResponse>(
                baseURL: Self.geocodingURL,
                path: "/v1/search",
                queryItems: [
                    URLQueryItem(name: "name", value: candidate),
                    URLQueryItem(name: "count", value: "1"),
                    URLQueryItem(name: "language", value: Locale.current.language.languageCode?.identifier ?? "en"),
                    URLQueryItem(name: "format", value: "json"),
                ]
            )
            if let place = try await client.send(endpoint).results?.first {
                return place
            }
        }
        return nil
    }

    static func isInForecastWindow(_ date: Date, now: Date = .now) -> Bool {
        let cal = Calendar.current
        let today = cal.startOfDay(for: now)
        guard let last = cal.date(byAdding: .day, value: forecastWindowDays, to: today) else { return false }
        let day = cal.startOfDay(for: date)
        return day >= today && day <= last
    }

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()
}

// MARK: - Response DTOs (snake_case mirrors the API)

struct GeocodingResponse: Decodable {
    struct Place: Decodable {
        var name: String
        var latitude: Double
        var longitude: Double
        var country: String?

        var displayName: String {
            [name, country].compactMap { $0 }.joined(separator: ", ")
        }
    }
    var results: [Place]?
}

struct ForecastResponse: Decodable {
    struct Daily: Decodable {
        var time: [String]
        var weather_code: [Int?]
        var temperature_2m_max: [Double?]
        var temperature_2m_min: [Double?]
        var precipitation_probability_max: [Int?]?
    }
    var daily: Daily
}

/// WMO weather interpretation codes used by Open-Meteo.
enum WeatherCode {
    static func symbol(for code: Int) -> String {
        switch code {
        case 0: "sun.max.fill"
        case 1, 2: "cloud.sun.fill"
        case 3: "cloud.fill"
        case 45, 48: "cloud.fog.fill"
        case 51...57: "cloud.drizzle.fill"
        case 61...67: "cloud.rain.fill"
        case 71...77, 85, 86: "cloud.snow.fill"
        case 80...82: "cloud.heavyrain.fill"
        case 95...99: "cloud.bolt.rain.fill"
        default: "thermometer.medium"
        }
    }

    static func summary(for code: Int) -> String {
        switch code {
        case 0: "Clear sky"
        case 1: "Mostly clear"
        case 2: "Partly cloudy"
        case 3: "Overcast"
        case 45, 48: "Fog"
        case 51...57: "Drizzle"
        case 61...67: "Rain"
        case 71...77: "Snow"
        case 80...82: "Rain showers"
        case 85, 86: "Snow showers"
        case 95...99: "Thunderstorm"
        default: "Unknown"
        }
    }
}
