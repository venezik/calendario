//
//  LoginView.swift
//  Calendario
//
//  Created by Yaroslav on 8/10/25.
//

import SwiftUI

struct LoginView: View {
    @EnvironmentObject private var session: SessionStore
    @StateObject private var viewModel = LoginViewViewModel()
    @FocusState private var focus: Field?

    private enum Field { case email, password }

    var body: some View {
        ZStack {
            AuthBackground()

            ScrollView {
                VStack(spacing: 28) {
                    LoginHeaderView()
                        .padding(.top, 70)

                    VStack(spacing: 14) {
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

                        SecureField("", text: $viewModel.password,
                                    prompt: Text("Password").foregroundStyle(Theme.secondaryText))
                            .textContentType(.password)
                            .submitLabel(.go)
                            .focused($focus, equals: .password)
                            .onSubmit(login)
                            .nightField("lock.fill")

                        if let error = viewModel.errorMessage {
                            Label(error, systemImage: "exclamationmark.circle.fill")
                                .font(.footnote)
                                .foregroundStyle(CalendarColor.coral.color)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .transition(.opacity)
                        }

                        Button(action: login) {
                            if viewModel.isLoading {
                                ProgressView().tint(Theme.skyTop)
                            } else {
                                Text("Log in")
                            }
                        }
                        .buttonStyle(.primary)
                        .disabled(!viewModel.canSubmit)
                        .padding(.top, 6)

                        NavigationLink {
                            RegistrationView()
                        } label: {
                            HStack(spacing: 4) {
                                Text("Don't have an account?").foregroundStyle(Theme.secondaryText)
                                Text("Create one").fontWeight(.semibold).foregroundStyle(Theme.accent)
                            }
                            .font(.subheadline)
                        }
                        .padding(.top, 4)
                    }
                    .frame(maxWidth: 380)
                    .animation(.easeInOut, value: viewModel.errorMessage)

                    if session.mode == .demo {
                        DemoModeCard {
                            session.signInAsDemoUser()
                        }
                        .frame(maxWidth: 380)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 40)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private func login() {
        focus = nil
        Task { await viewModel.login(using: session) }
    }
}

/// Night sky, twinkling stars and the dunes, shared by the sign-in screens.
struct AuthBackground: View {
    var body: some View {
        ZStack {
            Theme.sky
            StarField(twinkle: true)
                .blendMode(.screen)
            DunesView()
        }
        .ignoresSafeArea()
        .ignoresSafeArea(.keyboard)
    }
}

/// Shown when the app has no Firebase config, so it can still be explored.
struct DemoModeCard: View {
    var action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Demo mode", systemImage: "sparkles")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.moon)
            Text("No GoogleService-Info.plist was found, so Calendario is using sample data stored only on this device.")
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
            Button("Try the demo", systemImage: "arrow.right.circle.fill", action: action)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.accent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

#Preview {
    NavigationStack {
        LoginView()
    }
    .environmentObject(SessionStore.preview(signedIn: false))
    .preferredColorScheme(.dark)
}
