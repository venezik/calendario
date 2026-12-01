//
//  CalendarViewModel.swift
//  Calendario
//
//  Created by Yaroslav on 8/10/25.
//

import Combine
import Foundation

/// Drives one shared calendar: its events (live from Firestore, cached in
/// Core Data), the month grid, holidays from the REST API, and the board.
@MainActor
final class CalendarViewViewModel: ObservableObject {
    enum Mode: String, CaseIterable, Identifiable {
        case month = "Month"
        case board = "Board"
        var id: String { rawValue }
    }

    @Published var displayedMonth: Date
    @Published var selectedDate: Date
    @Published private(set) var events: [CalendarEvent] = []
    @Published private(set) var holidays: [Holiday] = []
    @Published var errorMessage: String?

    let calendarId: String
    private let cache: LocalCache
    private let holidayRepository: HolidayRepository
    private var subscription: AnyCancellable?
    private var loadedHolidayKey: String?
    private let cal = Calendar.current

    init(calendarId: String, cache: LocalCache? = nil, holidayRepository: HolidayRepository? = nil, today: Date = .now) {
        self.calendarId = calendarId
        self.cache = cache ?? .shared
        self.holidayRepository = holidayRepository ?? .shared
        self.selectedDate = Calendar.current.startOfDay(for: today)
        self.displayedMonth = Calendar.current.dateInterval(of: .month, for: today)?.start ?? today
    }

    func start(repository: CalendarRepository) {
        guard subscription == nil else { return }
        events = cache.loadEvents(calendarId: calendarId)
        subscription = repository.observeEvents(calendarId: calendarId) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let events):
                self.events = events
                self.cache.replaceEvents(events, calendarId: self.calendarId)
            case .failure(let error):
                self.errorMessage = error.localizedDescription
            }
        }
    }

    // MARK: - Month grid

    var monthTitle: String {
        displayedMonth.formatted(.dateTime.month(.wide).year())
    }

    /// Weekday symbols starting at the user's first weekday ("M T W …").
    var weekdaySymbols: [String] {
        let symbols = cal.veryShortStandaloneWeekdaySymbols
        let first = cal.firstWeekday - 1
        return Array(symbols[first...] + symbols[..<first])
    }

    /// Cells for the month grid; `nil` cells pad the first week.
    var monthDays: [Date?] {
        guard let range = cal.range(of: .day, in: .month, for: displayedMonth) else { return [] }
        let weekday = cal.component(.weekday, from: displayedMonth)
        let leading = (weekday - cal.firstWeekday + 7) % 7
        let days = range.compactMap { cal.date(byAdding: .day, value: $0 - 1, to: displayedMonth) }
        return Array(repeating: nil, count: leading) + days
    }

    func showMonth(offset: Int) {
        guard let month = cal.date(byAdding: .month, value: offset, to: displayedMonth) else { return }
        displayedMonth = month
        if !cal.isDate(selectedDate, equalTo: month, toGranularity: .month) {
            selectedDate = month
        }
    }

    func goToToday() {
        let today = cal.startOfDay(for: .now)
        displayedMonth = cal.dateInterval(of: .month, for: today)?.start ?? today
        selectedDate = today
    }

    func select(_ day: Date) {
        selectedDate = cal.startOfDay(for: day)
    }

    func events(on day: Date) -> [CalendarEvent] {
        events.filter { $0.occurs(on: day) }.sorted { ($0.isAllDay ? 0 : 1, $0.start) < ($1.isAllDay ? 0 : 1, $1.start) }
    }

    func holidays(on day: Date) -> [Holiday] {
        holidays.filter { cal.isDate($0.date, inSameDayAs: day) }
    }

    var upcomingEvents: [CalendarEvent] {
        let now = Date.now
        return events.filter { $0.end >= now }.sorted { $0.start < $1.start }
    }

    // MARK: - Holidays (REST + Core Data cache)

    func loadHolidays(countryCode: String, enabled: Bool) async {
        guard enabled, !countryCode.isEmpty else {
            holidays = []
            loadedHolidayKey = nil
            return
        }
        let year = cal.component(.year, from: displayedMonth)
        let key = "\(countryCode)-\(year)"
        guard key != loadedHolidayKey else { return }
        loadedHolidayKey = key
        holidays = await holidayRepository.holidays(year: year, countryCode: countryCode)
    }

    // MARK: - Board

    func events(with status: CalendarEvent.Status) -> [CalendarEvent] {
        events.filter { $0.status == status }.sorted { $0.start < $1.start }
    }

    func move(eventId: String, to status: CalendarEvent.Status, repository: CalendarRepository) async {
        guard let index = events.firstIndex(where: { $0.id == eventId }), events[index].status != status else { return }
        // Optimistic update so the card moves immediately; the listener confirms it.
        var event = events[index]
        event.status = status
        events[index] = event
        await save(event, repository: repository)
    }

    func toggleChecklistItem(_ itemId: String, in eventId: String, repository: CalendarRepository) async {
        guard let index = events.firstIndex(where: { $0.id == eventId }),
              let itemIndex = events[index].checklist.firstIndex(where: { $0.id == itemId }) else { return }
        var event = events[index]
        event.checklist[itemIndex].isDone.toggle()
        events[index] = event
        await save(event, repository: repository)
    }

    func delete(_ event: CalendarEvent, repository: CalendarRepository) async {
        events.removeAll { $0.id == event.id }
        do {
            try await repository.deleteEvent(event)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func save(_ event: CalendarEvent, repository: CalendarRepository) async {
        do {
            try await repository.saveEvent(event)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
