//
//  NewCalendarViewViewModel.swift
//  Calendario
//
//  Created by Yaroslav on 8/10/25.
//

import Foundation

@MainActor
final class NewCalendarViewViewModel: ObservableObject {
    @Published var name = ""
    @Published var color: CalendarColor = .violet
    @Published private(set) var isSaving = false
    @Published private(set) var errorMessage: String?

    static let maxNameLength = 40

    var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    var canSave: Bool { !trimmedName.isEmpty && trimmedName.count <= Self.maxNameLength && !isSaving }

    /// Returns the new calendar on success.
    func create(owner: AppUser, repository: CalendarRepository) async -> SharedCalendar? {
        guard canSave else { return nil }
        isSaving = true
        defer { isSaving = false }
        let calendar = SharedCalendar.new(name: trimmedName, color: color, owner: owner)
        do {
            try await repository.createCalendar(calendar)
            return calendar
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }
}
