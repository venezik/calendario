//
//  MainViewModel.swift
//  Calendario
//
//  Created by Yaroslav on 8/10/25.
//

import Combine
import Foundation

/// State for the signed-in home screen: the user's calendars and pending invitations.
/// Calendars are shown from the Core Data cache first, then kept live by Firestore.
@MainActor
final class MainViewViewModel: ObservableObject {
    @Published private(set) var calendars: [SharedCalendar] = []
    @Published private(set) var invitations: [Invitation] = []
    @Published private(set) var hasLoaded = false
    @Published var errorMessage: String?

    private var subscriptions = Set<AnyCancellable>()
    private var startedFor: String?
    private let cache: LocalCache

    init(cache: LocalCache? = nil) {
        self.cache = cache ?? .shared
    }

    func start(user: AppUser, repository: CalendarRepository) {
        guard startedFor != user.id else { return }
        startedFor = user.id
        subscriptions.removeAll()

        calendars = cache.loadCalendars()
        hasLoaded = !calendars.isEmpty

        repository.observeCalendars(for: user.id) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let calendars):
                self.calendars = calendars
                self.cache.replaceCalendars(calendars)
            case .failure(let error):
                self.errorMessage = error.localizedDescription
            }
            self.hasLoaded = true
        }
        .store(in: &subscriptions)

        repository.observeInvitations(for: user.email) { [weak self] result in
            if case .success(let invitations) = result {
                self?.invitations = invitations
            }
        }
        .store(in: &subscriptions)
    }

    func calendar(id: String) -> SharedCalendar? {
        calendars.first { $0.id == id }
    }

    func respond(to invitation: Invitation, accept: Bool, user: AppUser, repository: CalendarRepository) async {
        do {
            try await repository.respond(to: invitation, accept: accept, as: user)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func remove(_ calendar: SharedCalendar, user: AppUser, repository: CalendarRepository) async {
        do {
            if calendar.ownerId == user.id {
                try await repository.deleteCalendar(calendar)
            } else {
                try await repository.leaveCalendar(calendar, user: user)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
