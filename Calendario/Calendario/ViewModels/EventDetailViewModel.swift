//
//  EventDetailViewModel.swift
//  Calendario
//

import Foundation

/// Loads the weather forecast for an event's location over REST.
@MainActor
final class EventDetailViewModel: ObservableObject {
    enum ForecastState: Equatable {
        case idle
        case loading
        case loaded(EventForecast)
        case unavailable(String)
    }

    @Published private(set) var forecast: ForecastState = .idle

    private let weather: WeatherProviding
    private var loadedKey: String?

    init(weather: WeatherProviding = OpenMeteoWeatherService()) {
        self.weather = weather
    }

    func loadForecast(for event: CalendarEvent) async {
        let location = event.location.trimmingCharacters(in: .whitespaces)
        let key = "\(location)|\(Calendar.current.startOfDay(for: event.start).timeIntervalSince1970)"
        guard key != loadedKey else { return }
        loadedKey = key

        guard !location.isEmpty else {
            forecast = .idle
            return
        }
        guard OpenMeteoWeatherService.isInForecastWindow(event.start) else {
            forecast = .unavailable(event.start < .now ? "No forecast for past days" : "Forecast appears 2 weeks before")
            return
        }
        forecast = .loading
        do {
            if let result = try await weather.forecast(for: location, on: event.start) {
                forecast = .loaded(result)
            } else {
                forecast = .unavailable("Couldn't find “\(location)”")
            }
        } catch {
            loadedKey = nil   // allow a retry
            forecast = .unavailable(error.localizedDescription)
        }
    }
}
