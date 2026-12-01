//
//  CalendarioTests.swift
//  CalendarioTests
//
//  Created by Yaroslav on 8/10/25.
//

import XCTest
@testable import Calendario

// MARK: - Networking

/// Intercepts URLSession requests so tests never touch the real network.
final class MockURLProtocol: URLProtocol {
    static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?
    static var requests: [URLRequest] = []

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.requests.append(request)
        guard let handler = Self.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}

    static func response(_ request: URLRequest, status: Int, json: String) -> (HTTPURLResponse, Data) {
        (HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!, Data(json.utf8))
    }
}

final class NetworkingTests: XCTestCase {
    private var client: URLSessionHTTPClient!

    override func setUp() {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        client = URLSessionHTTPClient(session: URLSession(configuration: config), maxRetries: 2, baseDelay: 0)
        MockURLProtocol.requests = []
        MockURLProtocol.handler = nil
    }

    func testEndpointBuildsURLWithPathAndQuery() throws {
        let endpoint = Endpoint<[Holiday]>(
            baseURL: URL(string: "https://example.com")!,
            path: "/api/v3/PublicHolidays/2026/DE",
            queryItems: [URLQueryItem(name: "a", value: "1 2")]
        )
        let request = try endpoint.urlRequest()
        XCTAssertEqual(request.url?.absoluteString, "https://example.com/api/v3/PublicHolidays/2026/DE?a=1%202")
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "application/json")
    }

    func testHolidayServiceDecodesResponse() async throws {
        MockURLProtocol.handler = { request in
            XCTAssertEqual(request.url?.path, "/api/v3/PublicHolidays/2026/US")
            return MockURLProtocol.response(request, status: 200, json: """
            [{"date":"2026-07-04","localName":"Independence Day","name":"Independence Day","countryCode":"US","global":true}]
            """)
        }
        let holidays = try await NagerHolidayService(client: client).holidays(year: 2026, countryCode: "us")

        XCTAssertEqual(holidays.count, 1)
        XCTAssertEqual(holidays.first?.name, "Independence Day")
        let parts = Calendar.current.dateComponents([.month, .day], from: holidays[0].date)
        XCTAssertEqual(parts.month, 7)
        XCTAssertEqual(parts.day, 4)
    }

    func testUnknownCountryReturnsNoHolidays() async throws {
        MockURLProtocol.handler = { MockURLProtocol.response($0, status: 404, json: "") }
        let holidays = try await NagerHolidayService(client: client).holidays(year: 2026, countryCode: "XX")
        XCTAssertTrue(holidays.isEmpty)
    }

    func testServerErrorIsRetriedThenSucceeds() async throws {
        var calls = 0
        MockURLProtocol.handler = { request in
            calls += 1
            return calls == 1
                ? MockURLProtocol.response(request, status: 503, json: "")
                : MockURLProtocol.response(request, status: 200, json: #"[{"countryCode":"DE","name":"Germany"}]"#)
        }
        let countries = try await NagerHolidayService(client: client).countries()
        XCTAssertEqual(countries.map(\.countryCode), ["DE"])
        XCTAssertEqual(calls, 2)
    }

    func testUnauthorizedIsNotRetried() async {
        MockURLProtocol.handler = { MockURLProtocol.response($0, status: 401, json: "") }
        do {
            _ = try await NagerHolidayService(client: client).countries()
            XCTFail("Expected an error")
        } catch NetworkError.unauthorized {
            XCTAssertEqual(MockURLProtocol.requests.count, 1)
        } catch {
            XCTFail("Unexpected error \(error)")
        }
    }

    func testWeatherServiceGeocodesThenFetchesForecast() async throws {
        MockURLProtocol.handler = { request in
            switch request.url?.host {
            case "geocoding-api.open-meteo.com":
                return MockURLProtocol.response(request, status: 200, json: """
                {"results":[{"name":"Berlin","latitude":52.52,"longitude":13.41,"country":"Germany"}]}
                """)
            default:
                XCTAssertTrue(request.url!.query!.contains("latitude=52.52"))
                return MockURLProtocol.response(request, status: 200, json: """
                {"daily":{"time":["2026-12-01"],"weather_code":[3],"temperature_2m_max":[5.2],
                 "temperature_2m_min":[-1.0],"precipitation_probability_max":[20]}}
                """)
            }
        }
        let forecast = try await OpenMeteoWeatherService(client: client).forecast(for: "Berlin", on: .now)

        XCTAssertEqual(forecast?.placeName, "Berlin, Germany")
        XCTAssertEqual(forecast?.summary, "Overcast")
        XCTAssertEqual(forecast?.precipitationChance, 20)
        XCTAssertEqual(MockURLProtocol.requests.count, 2)
    }

    func testForecastWindow() {
        XCTAssertTrue(OpenMeteoWeatherService.isInForecastWindow(.now))
        XCTAssertFalse(OpenMeteoWeatherService.isInForecastWindow(.now.addingTimeInterval(-86400 * 2)))
        XCTAssertFalse(OpenMeteoWeatherService.isInForecastWindow(.now.addingTimeInterval(86400 * 30)))
    }
}

// MARK: - Core Data

@MainActor
final class LocalCacheTests: XCTestCase {
    private var cache: LocalCache!
    private let owner = AppUser(id: "u1", name: "Alex Rivera", email: "alex@example.com", joined: .now)

    override func setUp() async throws {
        cache = LocalCache(persistence: PersistenceController(inMemory: true))
    }

    func testCalendarsRoundTrip() {
        let calendar = SharedCalendar.new(name: "Team", color: .teal, owner: owner)
        cache.replaceCalendars([calendar])

        let loaded = cache.loadCalendars()
        XCTAssertEqual(loaded, [calendar])
    }

    func testReplacingCalendarsRemovesStaleOnesAndTheirEvents() {
        let keep = SharedCalendar.new(name: "Keep", color: .violet, owner: owner)
        let drop = SharedCalendar.new(name: "Drop", color: .coral, owner: owner)
        cache.replaceCalendars([keep, drop])
        cache.replaceEvents([CalendarEvent.new(in: drop.id, on: .now, by: owner.id)], calendarId: drop.id)
        XCTAssertEqual(cache.stats().events, 1)

        cache.replaceCalendars([keep])

        XCTAssertEqual(cache.loadCalendars().map(\.id), [keep.id])
        XCTAssertEqual(cache.stats().events, 0, "events should cascade-delete with their calendar")
    }

    func testEventsRoundTripWithChecklist() {
        let calendar = SharedCalendar.new(name: "Team", color: .teal, owner: owner)
        cache.replaceCalendars([calendar])
        var event = CalendarEvent.new(in: calendar.id, on: .now, by: owner.id)
        event.title = "Review"
        event.status = .inProgress
        event.assigneeIds = [owner.id]
        event.checklist = [.init(title: "Prep", isDone: true), .init(title: "Ship")]

        cache.replaceEvents([event], calendarId: calendar.id)
        let loaded = cache.loadEvents(calendarId: calendar.id)

        XCTAssertEqual(loaded.count, 1)
        XCTAssertEqual(loaded.first?.title, "Review")
        XCTAssertEqual(loaded.first?.status, .inProgress)
        XCTAssertEqual(loaded.first?.checklist.map(\.title), ["Prep", "Ship"])
        XCTAssertEqual(loaded.first?.checklistProgress.done, 1)
    }

    func testHolidayCache() {
        XCTAssertNil(cache.holidays(year: 2026, countryCode: "DE"))
        cache.saveHolidays([Holiday(date: .now, localName: "Neujahr", name: "New Year's Day", countryCode: "DE")],
                           year: 2026, countryCode: "DE")
        XCTAssertEqual(cache.holidays(year: 2026, countryCode: "DE")?.first?.localName, "Neujahr")
        XCTAssertNil(cache.holidays(year: 2026, countryCode: "US"))
    }

    func testClearAll() {
        cache.replaceCalendars([SharedCalendar.new(name: "Team", color: .teal, owner: owner)])
        cache.saveHolidays([Holiday(date: .now, localName: "x", name: "x", countryCode: "DE")], year: 2026, countryCode: "DE")
        cache.clearAll()
        XCTAssertEqual(cache.stats(), LocalCache.Stats(calendars: 0, events: 0, holidays: 0))
    }
}

// MARK: - Models & logic

final class ModelTests: XCTestCase {
    func testMultiDayEventOccursOnEachDay() {
        let cal = Calendar.current
        let start = cal.date(from: DateComponents(year: 2026, month: 12, day: 3, hour: 9))!
        let end = cal.date(from: DateComponents(year: 2026, month: 12, day: 5, hour: 17))!
        var event = CalendarEvent.new(in: "c", on: start, by: "u")
        event.start = start
        event.end = end

        XCTAssertFalse(event.occurs(on: cal.date(from: DateComponents(year: 2026, month: 12, day: 2))!))
        XCTAssertTrue(event.occurs(on: cal.date(from: DateComponents(year: 2026, month: 12, day: 4))!))
        XCTAssertTrue(event.occurs(on: cal.date(from: DateComponents(year: 2026, month: 12, day: 5))!))
        XCTAssertFalse(event.occurs(on: cal.date(from: DateComponents(year: 2026, month: 12, day: 6))!))
    }

    func testInvitationIdIsDeterministicAndLowercased() {
        XCTAssertEqual(Invitation.makeId(calendarId: "cal1", email: "Maya@Example.com"), "cal1_maya@example.com")
    }

    func testEmailValidation() {
        XCTAssertTrue(Validation.isEmail("maya@example.com"))
        XCTAssertFalse(Validation.isEmail("maya@example"))
        XCTAssertFalse(Validation.isEmail("not an email"))
    }

    func testCountryFlag() {
        XCTAssertEqual(HolidayCountry(countryCode: "DE", name: "Germany").flag, "🇩🇪")
    }

    @MainActor
    func testMonthGridPadsFirstWeek() {
        let cal = Calendar.current
        let model = CalendarViewViewModel(calendarId: "c",
                                          cache: LocalCache(persistence: PersistenceController(inMemory: true)),
                                          today: cal.date(from: DateComponents(year: 2026, month: 2, day: 10))!)
        let days = model.monthDays
        let firstOfMonth = cal.date(from: DateComponents(year: 2026, month: 2, day: 1))!
        let expectedLeading = (cal.component(.weekday, from: firstOfMonth) - cal.firstWeekday + 7) % 7

        XCTAssertEqual(days.prefix(while: { $0 == nil }).count, expectedLeading)
        XCTAssertEqual(days.compactMap { $0 }.count, 28)
        XCTAssertTrue(cal.isDate(days.compactMap { $0 }.first!, inSameDayAs: firstOfMonth))
    }
}

// MARK: - Sharing flow (demo backend)

final class SharingFlowTests: XCTestCase {
    func testInviteAndAcceptAddsMember() async throws {
        let backend = DemoBackend(seeded: false, latency: .zero)
        let owner = AppUser(id: "owner", name: "Alex Rivera", email: "alex@example.com", joined: .now)
        let guest = AppUser(id: "guest", name: "Maya Chen", email: "maya@example.com", joined: .now)
        let calendar = SharedCalendar.new(name: "Team", color: .violet, owner: owner)
        try await backend.createCalendar(calendar)

        try await backend.sendInvitation(.new(for: calendar, from: owner, to: "Maya@Example.com"))

        let received = expectation(description: "guest sees the invite")
        var invitations: [Invitation] = []
        let inviteSub = backend.observeInvitations(for: guest.email) { result in
            if case .success(let items) = result, !items.isEmpty {
                invitations = items
                received.fulfill()
            }
        }
        await fulfillment(of: [received], timeout: 1)
        try await backend.respond(to: invitations[0], accept: true, as: guest)

        let joined = expectation(description: "guest sees the calendar")
        let calendarSub = backend.observeCalendars(for: guest.id) { result in
            if case .success(let items) = result, items.contains(where: { $0.id == calendar.id }) {
                joined.fulfill()
            }
        }
        await fulfillment(of: [joined], timeout: 1)
        _ = (inviteSub, calendarSub)
    }

    func testInvitingExistingMemberFails() async throws {
        let backend = DemoBackend(seeded: false, latency: .zero)
        let owner = AppUser(id: "owner", name: "Alex", email: "alex@example.com", joined: .now)
        let calendar = SharedCalendar.new(name: "Team", color: .violet, owner: owner)
        try await backend.createCalendar(calendar)

        do {
            try await backend.sendInvitation(.new(for: calendar, from: owner, to: owner.email))
            XCTFail("Expected alreadyMember")
        } catch BackendError.alreadyMember {
            // expected
        }
    }
}
