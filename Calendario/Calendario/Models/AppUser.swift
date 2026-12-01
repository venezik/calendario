//
//  AppUser.swift
//  Calendario
//
//  Created by Yaroslav on 8/10/25.
//

import Foundation

/// A Calendario account. Stored in Firestore at `users/{id}`.
/// Named `AppUser` so it doesn't collide with `FirebaseAuth.User`.
struct AppUser: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var email: String
    var joined: Date

    var initials: String {
        let parts = name.split(separator: " ").prefix(2)
        let letters = parts.compactMap(\.first).map(String.init).joined()
        return letters.isEmpty ? String(email.prefix(1)).uppercased() : letters.uppercased()
    }

    var firstName: String {
        name.split(separator: " ").first.map(String.init) ?? name
    }
}
