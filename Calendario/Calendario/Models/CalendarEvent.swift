//
//  CalendarEvent.swift
//  Calendario
//
//  Created by Yaroslav on 8/10/25.
//

import Foundation

/// An event on a shared calendar. Stored at `calendars/{calendarId}/events/{id}`.
///
/// Besides the usual calendar fields it carries Trello-style card data:
/// a status column, assignees and a checklist.
struct CalendarEvent: Codable, Identifiable, Hashable {
    var id: String
    var calendarId: String
    var title: String
    var notes: String
    var location: String
    var start: Date
    var end: Date
    var isAllDay: Bool
    var status: Status
    var assigneeIds: [String]
    var checklist: [ChecklistItem]
    var createdBy: String
    var updatedAt: Date

    enum Status: String, Codable, CaseIterable, Identifiable {
        case todo
        case inProgress
        case done

        var id: String { rawValue }

        var title: String {
            switch self {
            case .todo: "To do"
            case .inProgress: "In progress"
            case .done: "Done"
            }
        }

        var symbol: String {
            switch self {
            case .todo: "circle"
            case .inProgress: "circle.lefthalf.filled"
            case .done: "checkmark.circle.fill"
            }
        }
    }

    struct ChecklistItem: Codable, Hashable, Identifiable {
        var id: String = UUID().uuidString
        var title: String
        var isDone: Bool = false
    }

    var checklistProgress: (done: Int, total: Int) {
        (checklist.filter(\.isDone).count, checklist.count)
    }

    /// True if any part of the event falls on `day`.
    func occurs(on day: Date, calendar: Calendar = .current) -> Bool {
        let dayStart = calendar.startOfDay(for: day)
        guard let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) else { return false }
        return start < dayEnd && end >= dayStart
    }

    static func new(in calendarId: String, on day: Date, by uid: String) -> CalendarEvent {
        let cal = Calendar.current
        let hour = max(cal.component(.hour, from: .now) + 1, 9)
        let start = cal.date(bySettingHour: min(hour, 22), minute: 0, second: 0, of: day) ?? day
        return CalendarEvent(
            id: UUID().uuidString,
            calendarId: calendarId,
            title: "",
            notes: "",
            location: "",
            start: start,
            end: start.addingTimeInterval(3600),
            isAllDay: false,
            status: .todo,
            assigneeIds: [],
            checklist: [],
            createdBy: uid,
            updatedAt: .now
        )
    }
}
