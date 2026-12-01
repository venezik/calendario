//
//  InviteView.swift
//  Calendario
//

import SwiftUI

/// Members of a calendar, plus inviting new people by email.
struct InviteView: View {
    let calendar: SharedCalendar
    let user: AppUser

    @EnvironmentObject private var session: SessionStore
    @StateObject private var viewModel = InviteViewModel()
    @Environment(\.dismiss) private var dismiss
    @FocusState private var emailFocused: Bool

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 10) {
                        TextField("name@example.com", text: $viewModel.email)
                            .textInputAutocapitalization(.never)
                            .keyboardType(.emailAddress)
                            .autocorrectionDisabled()
                            .textContentType(.emailAddress)
                            .submitLabel(.send)
                            .focused($emailFocused)
                            .onSubmit(send)
                        Button(action: send) {
                            if viewModel.isSending {
                                ProgressView()
                            } else {
                                Image(systemName: "paperplane.fill")
                            }
                        }
                        .disabled(!viewModel.canSend)
                        .accessibilityLabel("Send invite")
                    }
                    if let error = viewModel.errorMessage {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(CalendarColor.coral.color)
                    }
                } header: {
                    Text("Invite by email")
                } footer: {
                    Text("They'll find the invite in their Inbox, even if they sign up later with this email.")
                }
                .nightRow()

                if !viewModel.sentTo.isEmpty {
                    Section("Sent") {
                        ForEach(viewModel.sentTo, id: \.self) { email in
                            Label(email, systemImage: "checkmark.circle.fill")
                                .foregroundStyle(.white)
                                .symbolRenderingMode(.multicolor)
                        }
                    }
                    .nightRow()
                }

                Section("Members · \(calendar.memberIds.count)") {
                    ForEach(calendar.sortedMembers, id: \.id) { entry in
                        HStack(spacing: 12) {
                            AvatarView(name: entry.member.name, size: 36)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.id == user.id ? "\(entry.member.name) (you)" : entry.member.name)
                                    .foregroundStyle(.white)
                                Text(entry.member.email)
                                    .font(.caption)
                                    .foregroundStyle(Theme.secondaryText)
                            }
                            Spacer()
                            if entry.member.role == .owner {
                                Text("Owner")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Theme.moon)
                            }
                        }
                    }
                }
                .nightRow()
            }
            .nightListBackground()
            .navigationTitle(calendar.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sensoryFeedback(.success, trigger: viewModel.sentTo.count)
        }
        .presentationDetents([.medium, .large])
    }

    private func send() {
        Task { await viewModel.send(for: calendar, from: user, repository: session.repository) }
    }
}
