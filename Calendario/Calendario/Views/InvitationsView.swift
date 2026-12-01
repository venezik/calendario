//
//  InvitationsView.swift
//  Calendario
//

import SwiftUI

/// Inbox tab: pending invitations addressed to the user's email.
struct InvitationsView: View {
    let user: AppUser
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var model: MainViewViewModel
    @State private var responding: Set<String> = []

    var body: some View {
        NavigationStack {
            ScrollView {
                if model.invitations.isEmpty {
                    ContentUnavailableView("No invitations",
                                           systemImage: "tray",
                                           description: Text("When someone invites you to a calendar, it will show up here."))
                        .padding(.top, 80)
                } else {
                    LazyVStack(spacing: 14) {
                        ForEach(model.invitations) { invitation in
                            card(for: invitation)
                                .transition(.asymmetric(insertion: .opacity, removal: .move(edge: .leading).combined(with: .opacity)))
                        }
                    }
                    .padding(20)
                }
            }
            .animation(.easeInOut, value: model.invitations)
            .background(NightBackground())
            .navigationTitle("Inbox")
        }
    }

    private func card(for invitation: Invitation) -> some View {
        let isBusy = responding.contains(invitation.id)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(invitation.calendarColor.color.gradient)
                    .frame(width: 44, height: 44)
                    .overlay {
                        Image(systemName: "calendar.badge.plus")
                            .foregroundStyle(.white)
                    }
                VStack(alignment: .leading, spacing: 3) {
                    Text(invitation.calendarName)
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text("\(invitation.fromName) invited you · \(invitation.createdAt.formatted(.relative(presentation: .named)))")
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                }
            }
            HStack(spacing: 12) {
                Button {
                    respond(invitation, accept: false)
                } label: {
                    Text("Decline")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Theme.card, in: Capsule())
                }
                .foregroundStyle(.white)

                Button {
                    respond(invitation, accept: true)
                } label: {
                    Group {
                        if isBusy { ProgressView().tint(Theme.skyTop) } else { Text("Join calendar") }
                    }
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(Theme.accentGradient, in: Capsule())
                }
                .foregroundStyle(Theme.skyTop)
            }
            .disabled(isBusy)
        }
        .glassCard()
    }

    private func respond(_ invitation: Invitation, accept: Bool) {
        responding.insert(invitation.id)
        Task {
            await model.respond(to: invitation, accept: accept, user: user, repository: session.repository)
            responding.remove(invitation.id)
        }
    }
}
