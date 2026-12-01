//
//  RegistrationView.swift
//  Calendario
//
//  Created by Yaroslav on 8/10/25.
//

import SwiftUI

struct RegistrationView: View {
    @EnvironmentObject private var session: SessionStore
    @StateObject private var viewModel = RegistrationViewViewModel()
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focus: Field?

    private enum Field { case name, email, password }

    var body: some View {
        ZStack {
            AuthBackground()

            ScrollView {
                VStack(spacing: 28) {
                    LoginHeaderView(subtitle: "Create an account to start sharing.")
                        .padding(.top, 70)

                    VStack(spacing: 14) {
                        TextField("", text: $viewModel.name,
                                  prompt: Text("Full name").foregroundStyle(Theme.secondaryText))
                            .textContentType(.name)
                            .submitLabel(.next)
                            .focused($focus, equals: .name)
                            .onSubmit { focus = .email }
                            .nightField("person.fill")

                        TextField("", text: $viewModel.email,
                                  prompt: Text("Email").foregroundStyle(Theme.secondaryText))
                            .textInputAutocapitalization(.never)
                            .keyboardType(.emailAddress)
                            .textContentType(.username)
                            .autocorrectionDisabled()
                            .submitLabel(.next)
                            .focused($focus, equals: .email)
                            .onSubmit { focus = .password }
                            .nightField("envelope.fill")

                        VStack(alignment: .leading, spacing: 6) {
                            SecureField("", text: $viewModel.password,
                                        prompt: Text("Password").foregroundStyle(Theme.secondaryText))
                                .textContentType(.newPassword)
                                .submitLabel(.join)
                                .focused($focus, equals: .password)
                                .onSubmit(register)
                                .nightField("lock.fill")
                            if let hint = viewModel.passwordHint {
                                Text(hint)
                                    .font(.caption)
                                    .foregroundStyle(Theme.moon)
                                    .padding(.leading, 4)
                            }
                        }

                        if let error = viewModel.errorMessage {
                            Label(error, systemImage: "exclamationmark.circle.fill")
                                .font(.footnote)
                                .foregroundStyle(CalendarColor.coral.color)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        Button(action: register) {
                            if viewModel.isLoading {
                                ProgressView().tint(Theme.skyTop)
                            } else {
                                Text("Create account")
                            }
                        }
                        .buttonStyle(.primary)
                        .disabled(viewModel.isLoading)
                        .padding(.top, 6)

                        Button {
                            dismiss()
                        } label: {
                            HStack(spacing: 4) {
                                Text("Already have an account?").foregroundStyle(Theme.secondaryText)
                                Text("Log in").fontWeight(.semibold).foregroundStyle(Theme.accent)
                            }
                            .font(.subheadline)
                        }
                        .padding(.top, 4)
                    }
                    .frame(maxWidth: 380)
                    .animation(.easeInOut, value: viewModel.errorMessage)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 40)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private func register() {
        focus = nil
        Task { await viewModel.register(using: session) }
    }
}

#Preview {
    NavigationStack {
        RegistrationView()
    }
    .environmentObject(SessionStore.preview(signedIn: false))
    .preferredColorScheme(.dark)
}
