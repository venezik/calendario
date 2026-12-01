//
//  SharedCalendar.swift
//  Calendario
//
//  Created by Yaroslav on 8/10/25.
//

import SwiftUI

/// A calendar shared by one or more people. Stored in Firestore at `calendars/{id}`.
/// Named `SharedCalendar` so it doesn't shadow `Foundation.Calendar`.
struct SharedCalendar: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var color: CalendarColor
    var ownerId: String
    /// Flat list of member uids, so Firestore can query `memberIds array-contains uid`
    /// and security rules can check membership cheaply.
    var memberIds: [String]
    /// Display info for each member, keyed by uid.
    var members: [String: Member]
    var createdAt: Date

    struct Member: Codable, Hashable {
        var name: String
        var email: String
        var role: Role
    }

    enum Role: String, Codable {
        case owner
        case member
    }

    /// Members sorted with the owner first, then alphabetically.
    var sortedMembers: [(id: String, member: Member)] {
        members
            .map { (id: $0.key, member: $0.value) }
            .sorted { lhs, rhs in
                if lhs.member.role != rhs.member.role { return lhs.member.role == .owner }
                return lhs.member.name.localizedCaseInsensitiveCompare(rhs.member.name) == .orderedAscending
            }
    }

    func memberName(_ uid: String) -> String {
        members[uid]?.name ?? "Unknown"
    }

    static func new(name: String, color: CalendarColor, owner: AppUser) -> SharedCalendar {
        SharedCalendar(
            id: UUID().uuidString,
            name: name,
            color: color,
            ownerId: owner.id,
            memberIds: [owner.id],
            members: [owner.id: Member(name: owner.name, email: owner.email, role: .owner)],
            createdAt: .now
        )
    }
}

/// The palette a calendar can be tagged with.
enum CalendarColor: String, Codable, CaseIterable, Identifiable {
    case violet, indigo, sky, teal, lime, amber, coral, rose

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .violet: Color(red: 0.55, green: 0.40, blue: 1.00)
        case .indigo: Color(red: 0.35, green: 0.38, blue: 0.95)
        case .sky:    Color(red: 0.20, green: 0.62, blue: 0.98)
        case .teal:   Color(red: 0.10, green: 0.72, blue: 0.68)
        case .lime:   Color(red: 0.45, green: 0.76, blue: 0.24)
        case .amber:  Color(red: 0.98, green: 0.68, blue: 0.15)
        case .coral:  Color(red: 0.98, green: 0.45, blue: 0.35)
        case .rose:   Color(red: 0.93, green: 0.30, blue: 0.55)
        }
    }

    var displayName: String { rawValue.capitalized }
}
