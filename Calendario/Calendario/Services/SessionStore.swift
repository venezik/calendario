//
//  SessionStore.swift
//  Calendario
//

import Combine
import FirebaseCore
import Foundation

/// App-wide session: who is signed in and which backend is in use.
/// Injected into the view hierarchy as an environment object.
@MainActor
final class SessionStore: ObservableObject {
    enum Mode {
        case firebase
        case demo
    }

    enum State: Equatable {
        case loading
        case signedOut
        case signedIn(AppUser)
    }

    @Published private(set) var state: State = .loading

    let mode: Mode
    let auth: AuthProviding
    let repository: CalendarRepository

    var currentUser: AppUser? {
        if case .signedIn(let user) = state { return user }
        return nil
    }

    private var authSubscription: AnyCancellable?
    private let defaults: UserDefaults
    private static let cachedUserKey = "session.cachedUser"

    init(mode: Mode, auth: AuthProviding, repository: CalendarRepository, defaults: UserDefaults = .standard) {
        self.mode = mode
        self.auth = auth
        self.repository = repository
        self.defaults = defaults
        authSubscription = auth.observeAuthState { [weak self] uid in
            Task { @MainActor in await self?.authStateChanged(uid: uid) }
        }
    }

    /// Uses Firebase when GoogleService-Info.plist was found at launch, otherwise the demo backend.
    static func makeDefault() -> SessionStore {
        if FirebaseApp.app() != nil {
            return SessionStore(mode: .firebase, auth: FirebaseAuthProvider(), repository: FirestoreCalendarRepository())
        }
        let demo = DemoBackend()
        return SessionStore(mode: .demo, auth: demo, repository: demo)
    }

    static func preview(signedIn: Bool = true) -> SessionStore {
        let demo = DemoBackend(latency: .zero)
        if signedIn { demo.signInAsDemoUser() }
        return SessionStore(mode: .demo, auth: demo, repository: demo, defaults: UserDefaults(suiteName: "preview") ?? .standard)
    }

    // MARK: - Actions

    /// Called after registration so the profile shows up immediately,
    /// without waiting for the auth listener to round-trip.
    func didRegister(_ user: AppUser) async {
        try? await repository.saveUser(user)
        setSignedIn(user)
    }

    func signOut() {
        try? auth.signOut()
        defaults.removeObject(forKey: Self.cachedUserKey)
        LocalCache.shared.clearAll()
        state = .signedOut
    }

    func signInAsDemoUser() {
        (auth as? DemoBackend)?.signInAsDemoUser()
    }

    // MARK: - Private

    private func authStateChanged(uid: String?) async {
        guard let uid else {
            state = .signedOut
            return
        }
        if currentUser?.id == uid { return }

        // Show the last known profile right away (UserDefaults), then refresh it.
        if let cached = cachedUser(), cached.id == uid {
            state = .signedIn(cached)
        }
        do {
            if let user = try await repository.fetchUser(id: uid) {
                setSignedIn(user)
            } else if let account = auth.currentAccount {
                // Profile document is missing (e.g. registration was interrupted): recreate it.
                let user = AppUser(id: account.uid,
                                   name: account.displayName ?? account.email.components(separatedBy: "@").first ?? "Me",
                                   email: account.email.lowercased(),
                                   joined: .now)
                try? await repository.saveUser(user)
                setSignedIn(user)
            }
        } catch {
            if currentUser == nil, let account = auth.currentAccount {
                // Offline with no cached profile: fall back to what Auth knows.
                setSignedIn(AppUser(id: account.uid, name: account.displayName ?? account.email,
                                    email: account.email.lowercased(), joined: .now))
            }
        }
    }

    private func setSignedIn(_ user: AppUser) {
        state = .signedIn(user)
        if let data = try? JSONEncoder().encode(user) {
            defaults.set(data, forKey: Self.cachedUserKey)
        }
    }

    private func cachedUser() -> AppUser? {
        guard let data = defaults.data(forKey: Self.cachedUserKey) else { return nil }
        return try? JSONDecoder().decode(AppUser.self, from: data)
    }
}
