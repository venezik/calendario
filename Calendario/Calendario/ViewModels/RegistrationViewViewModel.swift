//
//  RegistrationViewModel.swift
//  Calendario
//
//  Created by Yaroslav on 8/10/25.
//

import Foundation

@MainActor
final class RegistrationViewViewModel: ObservableObject {
    @Published var name = ""
    @Published var email = ""
    @Published var password = ""
    @Published private(set) var errorMessage: String?
    @Published private(set) var isLoading = false

    static let minimumPasswordLength = 6

    var passwordHint: String? {
        guard !password.isEmpty, password.count < Self.minimumPasswordLength else { return nil }
        return "At least \(Self.minimumPasswordLength) characters"
    }

    func register(using session: SessionStore) async {
        guard validate() else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let user = try await session.auth.register(
                name: name.trimmingCharacters(in: .whitespaces),
                email: email.trimmingCharacters(in: .whitespaces),
                password: password
            )
            await session.didRegister(user)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func validate() -> Bool {
        let name = name.trimmingCharacters(in: .whitespaces)
        let email = email.trimmingCharacters(in: .whitespaces)
        if name.isEmpty || email.isEmpty || password.isEmpty {
            errorMessage = "Fill in every field."
        } else if !Validation.isEmail(email) {
            errorMessage = "That doesn't look like an email address."
        } else if password.count < Self.minimumPasswordLength {
            errorMessage = "Use at least \(Self.minimumPasswordLength) characters for your password."
        } else {
            errorMessage = nil
        }
        return errorMessage == nil
    }
}
