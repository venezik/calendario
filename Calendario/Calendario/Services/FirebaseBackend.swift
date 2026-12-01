//
//  FirebaseBackend.swift
//  Calendario
//
//  Firebase Auth for accounts and Cloud Firestore for shared data.
//  Firestore layout (see firestore.rules at the repo root):
//
//    users/{uid}
//    calendars/{calendarId}                 memberIds[], members{uid: {name,email,role}}
//    calendars/{calendarId}/events/{eventId}
//    invitations/{calendarId}_{email}
//

import Combine
import FirebaseAuth
import FirebaseFirestore
import Foundation

final class FirebaseAuthProvider: AuthProviding {
    private var auth: Auth { Auth.auth() }

    var currentAccount: AuthAccount? {
        guard let user = auth.currentUser else { return nil }
        return AuthAccount(uid: user.uid, email: user.email ?? "", displayName: user.displayName)
    }

    func observeAuthState(_ handler: @escaping (String?) -> Void) -> AnyCancellable {
        let handle = auth.addStateDidChangeListener { _, user in
            handler(user?.uid)
        }
        return AnyCancellable { [weak self] in
            self?.auth.removeStateDidChangeListener(handle)
        }
    }

    func signIn(email: String, password: String) async throws {
        do {
            _ = try await auth.signIn(withEmail: email, password: password)
        } catch {
            throw Self.friendly(error)
        }
    }

    func register(name: String, email: String, password: String) async throws -> AppUser {
        do {
            let result = try await auth.createUser(withEmail: email, password: password)
            let change = result.user.createProfileChangeRequest()
            change.displayName = name
            try? await change.commitChanges()
            return AppUser(id: result.user.uid, name: name, email: email.lowercased(), joined: .now)
        } catch {
            throw Self.friendly(error)
        }
    }

    func signOut() throws {
        try auth.signOut()
    }

    /// Maps Firebase Auth error codes to messages people can act on.
    private static func friendly(_ error: Error) -> Error {
        guard let code = AuthErrorCode(rawValue: (error as NSError).code) else { return error }
        switch code {
        case .wrongPassword, .invalidCredential, .userNotFound:
            return BackendError.invalidCredentials
        case .emailAlreadyInUse:
            return BackendError.emailInUse
        case .networkError:
            return NetworkError.offline
        default:
            return error
        }
    }
}

final class FirestoreCalendarRepository: CalendarRepository {
    private let db = Firestore.firestore()

    private var users: CollectionReference { db.collection("users") }
    private var calendars: CollectionReference { db.collection("calendars") }
    private var invitations: CollectionReference { db.collection("invitations") }
    private func events(_ calendarId: String) -> CollectionReference {
        calendars.document(calendarId).collection("events")
    }

    private func encode<T: Encodable>(_ value: T) throws -> [String: Any] {
        try Firestore.Encoder().encode(value)
    }

    /// Signing out revokes access, so every open listener fails with
    /// permission-denied at that moment. That's expected, not something to show.
    private static func shouldReport(_ error: Error) -> Bool {
        if let firestoreError = error as? FirestoreErrorCode,
           firestoreError.code == .permissionDenied,
           Auth.auth().currentUser == nil {
            return false
        }
        return true
    }

    // MARK: Users

    func fetchUser(id: String) async throws -> AppUser? {
        let snapshot = try await users.document(id).getDocument()
        guard snapshot.exists else { return nil }
        return try snapshot.data(as: AppUser.self)
    }

    func saveUser(_ user: AppUser) async throws {
        try await users.document(user.id).setData(encode(user))
    }

    // MARK: Calendars

    func observeCalendars(for userId: String, onChange: @escaping (Result<[SharedCalendar], Error>) -> Void) -> AnyCancellable {
        let registration = calendars
            .whereField("memberIds", arrayContains: userId)
            .addSnapshotListener { snapshot, error in
                if let error {
                    if Self.shouldReport(error) { onChange(.failure(error)) }
                    return
                }
                let items = snapshot?.documents.compactMap { try? $0.data(as: SharedCalendar.self) } ?? []
                onChange(.success(items.sorted { $0.createdAt < $1.createdAt }))
            }
        return AnyCancellable { registration.remove() }
    }

    func createCalendar(_ calendar: SharedCalendar) async throws {
        try await calendars.document(calendar.id).setData(encode(calendar))
    }

    /// Firestore doesn't delete subcollections with their parent, so events go first.
    func deleteCalendar(_ calendar: SharedCalendar) async throws {
        let eventDocs = try await events(calendar.id).getDocuments().documents
        let batch = db.batch()
        for doc in eventDocs {
            batch.deleteDocument(doc.reference)
        }
        batch.deleteDocument(calendars.document(calendar.id))
        try await batch.commit()
    }

    func leaveCalendar(_ calendar: SharedCalendar, user: AppUser) async throws {
        try await calendars.document(calendar.id).updateData([
            "memberIds": FieldValue.arrayRemove([user.id]),
            "members.\(user.id)": FieldValue.delete(),
        ])
    }

    func addMember(_ user: AppUser, to calendarId: String) async throws {
        try await calendars.document(calendarId).updateData([
            "memberIds": FieldValue.arrayUnion([user.id]),
            "members.\(user.id)": try encode(SharedCalendar.Member(name: user.name, email: user.email, role: .member)),
        ])
    }

    // MARK: Events

    func observeEvents(calendarId: String, onChange: @escaping (Result<[CalendarEvent], Error>) -> Void) -> AnyCancellable {
        let registration = events(calendarId)
            .order(by: "start")
            .addSnapshotListener { snapshot, error in
                if let error {
                    if Self.shouldReport(error) { onChange(.failure(error)) }
                    return
                }
                let items = snapshot?.documents.compactMap { try? $0.data(as: CalendarEvent.self) } ?? []
                onChange(.success(items))
            }
        return AnyCancellable { registration.remove() }
    }

    func saveEvent(_ event: CalendarEvent) async throws {
        var event = event
        event.updatedAt = .now
        try await events(event.calendarId).document(event.id).setData(encode(event))
    }

    func deleteEvent(_ event: CalendarEvent) async throws {
        try await events(event.calendarId).document(event.id).delete()
    }

    // MARK: Invitations

    func sendInvitation(_ invitation: Invitation) async throws {
        try await invitations.document(invitation.id).setData(encode(invitation))
    }

    func observeInvitations(for email: String, onChange: @escaping (Result<[Invitation], Error>) -> Void) -> AnyCancellable {
        let registration = invitations
            .whereField("toEmail", isEqualTo: email.lowercased())
            .whereField("status", isEqualTo: Invitation.Status.pending.rawValue)
            .addSnapshotListener { snapshot, error in
                if let error {
                    if Self.shouldReport(error) { onChange(.failure(error)) }
                    return
                }
                let items = snapshot?.documents.compactMap { try? $0.data(as: Invitation.self) } ?? []
                onChange(.success(items.sorted { $0.createdAt > $1.createdAt }))
            }
        return AnyCancellable { registration.remove() }
    }

    /// Accepting joins the calendar and marks the invite in one atomic batch.
    /// Security rules allow a non-member to add themselves only while a
    /// pending invitation for their email exists.
    func respond(to invitation: Invitation, accept: Bool, as user: AppUser) async throws {
        let batch = db.batch()
        batch.updateData(
            ["status": (accept ? Invitation.Status.accepted : .declined).rawValue],
            forDocument: invitations.document(invitation.id)
        )
        if accept {
            batch.updateData([
                "memberIds": FieldValue.arrayUnion([user.id]),
                "members.\(user.id)": try encode(SharedCalendar.Member(name: user.name, email: user.email, role: .member)),
            ], forDocument: calendars.document(invitation.calendarId))
        }
        try await batch.commit()
    }
}
