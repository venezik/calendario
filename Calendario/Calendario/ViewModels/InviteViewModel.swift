//
//  InviteViewModel.swift
//  Calendario
//

import Foundation

@MainActor
final class InviteViewModel: ObservableObject {
    @Published var email = ""
    @Published private(set) var isSending = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var sentTo: [String] = []

    var canSend: Bool { Validation.isEmail(email.trimmingCharacters(in: .whitespaces)) && !isSending }

    func send(for calendar: SharedCalendar, from user: AppUser, repository: CalendarRepository) async {
        let address = email.trimmingCharacters(in: .whitespaces).lowercased()
        guard Validation.isEmail(address) else {
            errorMessage = "Enter a valid email address."
            return
        }
        if calendar.members.values.contains(where: { $0.email.lowercased() == address }) {
            errorMessage = "\(address) is already a member."
            return
        }
        isSending = true
        defer { isSending = false }
        do {
            try await repository.sendInvitation(.new(for: calendar, from: user, to: address))
            sentTo.insert(address, at: 0)
            email = ""
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
