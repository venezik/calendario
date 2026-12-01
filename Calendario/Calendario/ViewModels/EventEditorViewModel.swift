//
//  EventEditorViewModel.swift
//  Calendario
//

import Foundation

@MainActor
final class EventEditorViewModel: ObservableObject {
    @Published var draft: CalendarEvent
    @Published var newChecklistItem = ""
    @Published private(set) var isSaving = false
    @Published private(set) var errorMessage: String?

    let isNew: Bool

    init(event: CalendarEvent, isNew: Bool) {
        self.draft = event
        self.isNew = isNew
    }

    var canSave: Bool {
        !draft.title.trimmingCharacters(in: .whitespaces).isEmpty && draft.end >= draft.start && !isSaving
    }

    /// Moving the start keeps the event's length, like Calendar.app does.
    func startChanged(from oldStart: Date) {
        let duration = max(draft.end.timeIntervalSince(oldStart), 15 * 60)
        draft.end = draft.start.addingTimeInterval(duration)
    }

    func toggleAssignee(_ uid: String) {
        if let index = draft.assigneeIds.firstIndex(of: uid) {
            draft.assigneeIds.remove(at: index)
        } else {
            draft.assigneeIds.append(uid)
        }
    }

    func addChecklistItem() {
        let title = newChecklistItem.trimmingCharacters(in: .whitespaces)
        guard !title.isEmpty else { return }
        draft.checklist.append(.init(title: title))
        newChecklistItem = ""
    }

    func removeChecklistItems(at offsets: IndexSet) {
        draft.checklist.remove(atOffsets: offsets)
    }

    func save(repository: CalendarRepository) async -> Bool {
        guard canSave else { return false }
        isSaving = true
        defer { isSaving = false }
        var event = draft
        event.title = event.title.trimmingCharacters(in: .whitespaces)
        if event.isAllDay {
            let cal = Calendar.current
            event.start = cal.startOfDay(for: event.start)
            let endDay = cal.startOfDay(for: max(event.end, event.start))
            event.end = cal.date(byAdding: DateComponents(day: 1, second: -1), to: endDay) ?? event.end
        }
        do {
            try await repository.saveEvent(event)
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }
}
