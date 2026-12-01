//
//  Invitation.swift
//  Calendario
//
//  Created by Yaroslav on 8/10/25.
//

import Foundation

/// An invite to join a calendar, addressed by email so people can be invited
/// before they have an account. Stored at `invitations/{calendarId}_{email}`;
/// the deterministic id lets security rules look the invite up when it's accepted.
struct Invitation: Codable, Identifiable, Hashable {
    var id: String
    var calendarId: String
    var calendarName: String
    var calendarColor: CalendarColor
    var fromUid: String
    var fromName: String
    var toEmail: String
    var status: Status
    var createdAt: Date

    enum Status: String, Codable {
        case pending
        case accepted
        case declined
    }

    static func makeId(calendarId: String, email: String) -> String {
        "\(calendarId)_\(email.lowercased())"
    }

    static func new(for calendar: SharedCalendar, from user: AppUser, to email: String) -> Invitation {
        let email = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return Invitation(
            id: makeId(calendarId: calendar.id, email: email),
            calendarId: calendar.id,
            calendarName: calendar.name,
            calendarColor: calendar.color,
            fromUid: user.id,
            fromName: user.name,
            toEmail: email,
            status: .pending,
            createdAt: .now
        )
    }
}
