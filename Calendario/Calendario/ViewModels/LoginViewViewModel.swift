//
//  LoginViewModel.swift
//  Calendario
//
//  Created by Yaroslav on 8/10/25.
//

import Foundation

@MainActor
final class LoginViewViewModel: ObservableObject {
    @Published var email = ""
    @Published var password = ""
    @Published private(set) var errorMessage: String?
    @Published private(set) var isLoading = false

    var canSubmit: Bool {
        !email.trimmingCharacters(in: .whitespaces).isEmpty && !password.isEmpty && !isLoading
    }

    func login(using session: SessionStore) async {
        guard validate() else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            try await session.auth.signIn(email: email.trimmingCharacters(in: .whitespaces), password: password)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func validate() -> Bool {
        let trimmed = email.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, !password.isEmpty else {
            errorMessage = "Enter your email and password."
            return false
        }
        guard Validation.isEmail(trimmed) else {
            errorMessage = "That doesn't look like an email address."
            return false
        }
        return true
    }
}

enum Validation {
    static func isEmail(_ text: String) -> Bool {
        let pattern = #"^[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$"#
        return text.range(of: pattern, options: .regularExpression) != nil
    }
}
