//
//  Backend.swift
//  Calendario
//
//  The app talks to its backend only through these two protocols.
//  `FirebaseBackend` is the real implementation; `DemoBackend` is an
//  in-memory stand-in used for previews, tests, and running the app before
//  a GoogleService-Info.plist has been added.
//

import Combine
import Foundation

/// The signed-in account as the auth system knows it.
struct AuthAccount {
    var uid: String
    var email: String
    var displayName: String?
}

protocol AuthProviding: AnyObject {
    var currentAccount: AuthAccount? { get }
    /// Calls `handler` with the current uid right away and again whenever it changes.
    func observeAuthState(_ handler: @escaping (String?) -> Void) -> AnyCancellable
    func signIn(email: String, password: String) async throws
    func register(name: String, email: String, password: String) async throws -> AppUser
    func signOut() throws
}

protocol CalendarRepository: AnyObject {
    // Users
    func fetchUser(id: String) async throws -> AppUser?
    func saveUser(_ user: AppUser) async throws

    // Calendars
    func observeCalendars(for userId: String, onChange: @escaping (Result<[SharedCalendar], Error>) -> Void) -> AnyCancellable
    func createCalendar(_ calendar: SharedCalendar) async throws
    func deleteCalendar(_ calendar: SharedCalendar) async throws
    func leaveCalendar(_ calendar: SharedCalendar, user: AppUser) async throws
    /// Adds someone directly. Used when a member accepts a nearby (Bluetooth) join request.
    func addMember(_ user: AppUser, to calendarId: String) async throws

    // Events
    func observeEvents(calendarId: String, onChange: @escaping (Result<[CalendarEvent], Error>) -> Void) -> AnyCancellable
    func saveEvent(_ event: CalendarEvent) async throws
    func deleteEvent(_ event: CalendarEvent) async throws

    // Invitations
    func sendInvitation(_ invitation: Invitation) async throws
    func observeInvitations(for email: String, onChange: @escaping (Result<[Invitation], Error>) -> Void) -> AnyCancellable
    func respond(to invitation: Invitation, accept: Bool, as user: AppUser) async throws
}

enum BackendError: LocalizedError {
    case notMember
    case alreadyMember
    case invalidCredentials
    case emailInUse
    case userNotFound

    var errorDescription: String? {
        switch self {
        case .notMember: "You're not a member of this calendar."
        case .alreadyMember: "That person is already a member."
        case .invalidCredentials: "The email or password is incorrect."
        case .emailInUse: "An account with this email already exists."
        case .userNotFound: "No account was found for this email."
        }
    }
}
