//
//  NewCalendarView.swift
//  Calendario
//
//  Created by Yaroslav on 8/10/25.
//

import SwiftUI

struct NewCalendarView: View {
    let user: AppUser
    var onCreated: (SharedCalendar) -> Void = { _ in }

    @EnvironmentObject private var session: SessionStore
    @StateObject private var viewModel = NewCalendarViewViewModel()
    @Environment(\.dismiss) private var dismiss
    @FocusState private var nameFocused: Bool

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 14), count: 4)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 28) {
                    // Live preview of the card
                    CalendarCard(calendar: previewCalendar, userId: user.id)
                        .animation(.spring(duration: 0.3), value: viewModel.color)

                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeader(title: "Name", trailing: "\(viewModel.trimmedName.count)/\(NewCalendarViewViewModel.maxNameLength)")
                        TextField("e.g. Design Team, Family, Lisbon Trip", text: $viewModel.name)
                            .focused($nameFocused)
                            .submitLabel(.done)
                            .onSubmit(create)
                            .padding(14)
                            .background(Theme.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: "Color")
                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(CalendarColor.allCases) { color in
                                Button {
                                    viewModel.color = color
                                } label: {
                                    Circle()
                                        .fill(color.color.gradient)
                                        .frame(height: 44)
                                        .overlay {
                                            if viewModel.color == color {
                                                Image(systemName: "checkmark")
                                                    .font(.headline.weight(.bold))
                                                    .foregroundStyle(.white)
                                            }
                                        }
                                        .overlay(Circle().strokeBorder(.white.opacity(viewModel.color == color ? 0.9 : 0), lineWidth: 2.5))
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(color.displayName)
                                .accessibilityAddTraits(viewModel.color == color ? .isSelected : [])
                            }
                        }
                    }

                    if let error = viewModel.errorMessage {
                        Label(error, systemImage: "exclamationmark.circle.fill")
                            .font(.footnote)
                            .foregroundStyle(CalendarColor.coral.color)
                    }

                    Text("You'll be the owner. Invite people from the calendar once it's created.")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                        .multilineTextAlignment(.center)
                }
                .padding(20)
            }
            .background(NightBackground(stars: false))
            .navigationTitle("New calendar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if viewModel.isSaving {
                        ProgressView()
                    } else {
                        Button("Create", action: create)
                            .fontWeight(.semibold)
                            .disabled(!viewModel.canSave)
                    }
                }
            }
            .onAppear { nameFocused = true }
        }
        .presentationDetents([.large])
        .sensoryFeedback(.selection, trigger: viewModel.color)
    }

    private var previewCalendar: SharedCalendar {
        var calendar = SharedCalendar.new(name: viewModel.trimmedName.isEmpty ? "New calendar" : viewModel.trimmedName,
                                          color: viewModel.color, owner: user)
        calendar.id = "preview"
        return calendar
    }

    private func create() {
        Task {
            if let calendar = await viewModel.create(owner: user, repository: session.repository) {
                dismiss()
                onCreated(calendar)
            }
        }
    }
}

#Preview {
    NewCalendarView(user: AppUser(id: "1", name: "Alex Rivera", email: "a@b.c", joined: .now))
        .environmentObject(SessionStore.preview())
        .preferredColorScheme(.dark)
}
