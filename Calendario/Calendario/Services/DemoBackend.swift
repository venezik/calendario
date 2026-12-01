//
//  DemoBackend.swift
//  Calendario
//
//  An in-memory backend with sample data. It is used for SwiftUI previews,
//  unit tests, and whenever the app runs without GoogleService-Info.plist,
//  so every screen can be tried before Firebase is set up.
//  Nothing here leaves the device and everything resets on relaunch.
//

import Combine
import Foundation

final class DemoBackend: AuthProviding, CalendarRepository {
    /// The account "Try the demo" signs in as.
    static let demoUserId = "demo-user"

    private struct Account {
        var user: AppUser
        var password: String
    }

    private let latency: Duration
    private var accounts: [String: Account] = [:]          // keyed by lowercased email
    private let session = CurrentValueSubject<String?, Never>(nil)
    private let calendars = CurrentValueSubject<[SharedCalendar], Never>([])
    private let events = CurrentValueSubject<[CalendarEvent], Never>([])
    private let invitations = CurrentValueSubject<[Invitation], Never>([])

    init(seeded: Bool = true, latency: Duration = .milliseconds(250)) {
        self.latency = latency
        if seeded { seed() }
    }

    // MARK: - AuthProviding

    var currentAccount: AuthAccount? {
        guard let uid = session.value, let user = accounts.values.first(where: { $0.user.id == uid })?.user else { return nil }
        return AuthAccount(uid: uid, email: user.email, displayName: user.name)
    }

    func observeAuthState(_ handler: @escaping (String?) -> Void) -> AnyCancellable {
        session.removeDuplicates().receive(on: DispatchQueue.main).sink(receiveValue: handler)
    }

    func signIn(email: String, password: String) async throws {
        try await Task.sleep(for: latency)
        guard let account = accounts[email.lowercased()], account.password == password else {
            throw BackendError.invalidCredentials
        }
        session.send(account.user.id)
    }

    /// Signs straight into the seeded demo account.
    func signInAsDemoUser() {
        session.send(Self.demoUserId)
    }

    func register(name: String, email: String, password: String) async throws -> AppUser {
        try await Task.sleep(for: latency)
        let key = email.lowercased()
        guard accounts[key] == nil else { throw BackendError.emailInUse }
        let user = AppUser(id: UUID().uuidString, name: name, email: key, joined: .now)
        accounts[key] = Account(user: user, password: password)
        session.send(user.id)
        return user
    }

    func signOut() throws {
        session.send(nil)
    }

    // MARK: - Users

    func fetchUser(id: String) async throws -> AppUser? {
        accounts.values.first { $0.user.id == id }?.user
    }

    func saveUser(_ user: AppUser) async throws {
        let key = user.email.lowercased()
        let password = accounts[key]?.password ?? ""
        accounts[key] = Account(user: user, password: password)
    }

    // MARK: - Calendars

    func observeCalendars(for userId: String, onChange: @escaping (Result<[SharedCalendar], Error>) -> Void) -> AnyCancellable {
        calendars
            .map { $0.filter { $0.memberIds.contains(userId) }.sorted { $0.createdAt < $1.createdAt } }
            .receive(on: DispatchQueue.main)
            .sink { onChange(.success($0)) }
    }

    func createCalendar(_ calendar: SharedCalendar) async throws {
        try await Task.sleep(for: latency)
        calendars.value.append(calendar)
    }

    func deleteCalendar(_ calendar: SharedCalendar) async throws {
        try await Task.sleep(for: latency)
        calendars.value.removeAll { $0.id == calendar.id }
        events.value.removeAll { $0.calendarId == calendar.id }
    }

    func leaveCalendar(_ calendar: SharedCalendar, user: AppUser) async throws {
        try await Task.sleep(for: latency)
        update(calendar.id) { calendar in
            calendar.memberIds.removeAll { $0 == user.id }
            calendar.members[user.id] = nil
        }
    }

    func addMember(_ user: AppUser, to calendarId: String) async throws {
        try await Task.sleep(for: latency)
        update(calendarId) { calendar in
            guard !calendar.memberIds.contains(user.id) else { return }
            calendar.memberIds.append(user.id)
            calendar.members[user.id] = .init(name: user.name, email: user.email, role: .member)
        }
    }

    private func update(_ calendarId: String, _ change: (inout SharedCalendar) -> Void) {
        guard let index = calendars.value.firstIndex(where: { $0.id == calendarId }) else { return }
        var copy = calendars.value[index]
        change(&copy)
        calendars.value[index] = copy
    }

    // MARK: - Events

    func observeEvents(calendarId: String, onChange: @escaping (Result<[CalendarEvent], Error>) -> Void) -> AnyCancellable {
        events
            .map { $0.filter { $0.calendarId == calendarId }.sorted { $0.start < $1.start } }
            .receive(on: DispatchQueue.main)
            .sink { onChange(.success($0)) }
    }

    func saveEvent(_ event: CalendarEvent) async throws {
        try await Task.sleep(for: latency / 2)
        var event = event
        event.updatedAt = .now
        if let index = events.value.firstIndex(where: { $0.id == event.id }) {
            events.value[index] = event
        } else {
            events.value.append(event)
        }
    }

    func deleteEvent(_ event: CalendarEvent) async throws {
        try await Task.sleep(for: latency / 2)
        events.value.removeAll { $0.id == event.id }
    }

    // MARK: - Invitations

    func sendInvitation(_ invitation: Invitation) async throws {
        try await Task.sleep(for: latency)
        if let calendar = calendars.value.first(where: { $0.id == invitation.calendarId }),
           calendar.members.values.contains(where: { $0.email.lowercased() == invitation.toEmail }) {
            throw BackendError.alreadyMember
        }
        invitations.value.removeAll { $0.id == invitation.id }
        invitations.value.append(invitation)
    }

    func observeInvitations(for email: String, onChange: @escaping (Result<[Invitation], Error>) -> Void) -> AnyCancellable {
        let email = email.lowercased()
        return invitations
            .map { $0.filter { $0.toEmail == email && $0.status == .pending }.sorted { $0.createdAt > $1.createdAt } }
            .receive(on: DispatchQueue.main)
            .sink { onChange(.success($0)) }
    }

    func respond(to invitation: Invitation, accept: Bool, as user: AppUser) async throws {
        try await Task.sleep(for: latency)
        if let index = invitations.value.firstIndex(where: { $0.id == invitation.id }) {
            invitations.value[index].status = accept ? .accepted : .declined
        }
        if accept {
            update(invitation.calendarId) { calendar in
                guard !calendar.memberIds.contains(user.id) else { return }
                calendar.memberIds.append(user.id)
                calendar.members[user.id] = .init(name: user.name, email: user.email, role: .member)
            }
        }
    }

    // MARK: - Sample data

    private func seed() {
        let me = AppUser(id: Self.demoUserId, name: "Alex Rivera", email: "alex@demo.calendario", joined: .now.addingTimeInterval(-86400 * 40))
        let maya = AppUser(id: "demo-maya", name: "Maya Chen", email: "maya@demo.calendario", joined: .now)
        let leo = AppUser(id: "demo-leo", name: "Leo Novak", email: "leo@demo.calendario", joined: .now)
        let sam = AppUser(id: "demo-sam", name: "Sam Okafor", email: "sam@demo.calendario", joined: .now)
        for user in [me, maya, leo, sam] {
            accounts[user.email] = Account(user: user, password: UUID().uuidString)
        }

        func member(_ user: AppUser, _ role: SharedCalendar.Role = .member) -> (String, SharedCalendar.Member) {
            (user.id, .init(name: user.name, email: user.email, role: role))
        }

        let design = SharedCalendar(
            id: "demo-design", name: "Design Team", color: .violet, ownerId: me.id,
            memberIds: [me.id, maya.id, leo.id],
            members: Dictionary(uniqueKeysWithValues: [member(me, .owner), member(maya), member(leo)]),
            createdAt: .now.addingTimeInterval(-86400 * 30))
        let trip = SharedCalendar(
            id: "demo-trip", name: "Lisbon Trip", color: .amber, ownerId: maya.id,
            memberIds: [maya.id, me.id, sam.id],
            members: Dictionary(uniqueKeysWithValues: [member(maya, .owner), member(me), member(sam)]),
            createdAt: .now.addingTimeInterval(-86400 * 10))
        calendars.value = [design, trip]

        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        func at(_ dayOffset: Int, _ hour: Int, _ minute: Int = 0) -> Date {
            let day = cal.date(byAdding: .day, value: dayOffset, to: today)!
            return cal.date(bySettingHour: hour, minute: minute, second: 0, of: day)!
        }
        func event(_ calendar: SharedCalendar, _ title: String, _ start: Date, hours: Double = 1,
                   status: CalendarEvent.Status = .todo, assignees: [AppUser] = [], location: String = "",
                   notes: String = "", checklist: [String] = [], done: Int = 0, allDay: Bool = false) -> CalendarEvent {
            CalendarEvent(
                id: UUID().uuidString, calendarId: calendar.id, title: title, notes: notes, location: location,
                start: start, end: start.addingTimeInterval(hours * 3600), isAllDay: allDay, status: status,
                assigneeIds: assignees.map(\.id),
                checklist: checklist.enumerated().map { .init(title: $1, isDone: $0 < done) },
                createdBy: me.id, updatedAt: .now)
        }

        events.value = [
            event(design, "Sprint planning", at(0, 10), hours: 1.5, status: .done, assignees: [me, maya, leo],
                  location: "Berlin", notes: "Bring your top 3 priorities.", checklist: ["Review backlog", "Estimate stories", "Assign owners"], done: 3),
            event(design, "Onboarding flow review", at(1, 14), status: .inProgress, assignees: [maya],
                  location: "Berlin", checklist: ["Wireframes", "Copy pass", "Prototype in Figma"], done: 1),
            event(design, "Design critique", at(3, 16), status: .todo, assignees: [me, leo]),
            event(design, "Icon set handoff", at(5, 11), status: .todo, assignees: [leo],
                  checklist: ["Export SVGs", "Write usage notes"]),
            event(design, "Team retro", at(-2, 17), status: .done, assignees: [me, maya, leo], location: "Berlin"),
            event(trip, "Flight to Lisbon", at(8, 7, 30), hours: 3, status: .todo, assignees: [me, maya, sam],
                  location: "Lisbon", checklist: ["Check in online", "Pack adapters"]),
            event(trip, "Book a tram tour", at(2, 12), status: .inProgress, assignees: [sam]),
            event(trip, "Day trip to Sintra", at(10, 9), hours: 8, status: .todo, assignees: [me, maya, sam], location: "Sintra"),
        ]

        invitations.value = [
            Invitation(id: Invitation.makeId(calendarId: "demo-bookclub", email: me.email),
                       calendarId: "demo-bookclub", calendarName: "Book Club", calendarColor: .teal,
                       fromUid: leo.id, fromName: leo.name, toEmail: me.email, status: .pending,
                       createdAt: .now.addingTimeInterval(-3600)),
        ]
        // The calendar behind the pending invite, so accepting it works.
        calendars.value.append(SharedCalendar(
            id: "demo-bookclub", name: "Book Club", color: .teal, ownerId: leo.id,
            memberIds: [leo.id, sam.id],
            members: Dictionary(uniqueKeysWithValues: [member(leo, .owner), member(sam)]),
            createdAt: .now.addingTimeInterval(-86400 * 60)))
        events.value.append(event(SharedCalendar.new(name: "", color: .teal, owner: leo).with(id: "demo-bookclub"),
                                  "Discuss chapter 4", at(6, 19), location: "Lisbon"))
    }
}

private extension SharedCalendar {
    func with(id: String) -> SharedCalendar {
        var copy = self
        copy.id = id
        return copy
    }
}
