//
//  CalendarListView.swift
//  Calendario
//

import SwiftUI

/// Home tab: every calendar the user belongs to.
struct CalendarListView: View {
    let user: AppUser
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var model: MainViewViewModel
    @EnvironmentObject private var network: NetworkMonitor

    @State private var showingNewCalendar = false
    @State private var showingJoinNearby = false
    @State private var path = NavigationPath()
    @State private var pendingRemoval: SharedCalendar?

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header

                    if !network.isConnected {
                        OfflineBanner()
                    }

                    if model.calendars.isEmpty && model.hasLoaded {
                        emptyState
                    } else if model.calendars.isEmpty {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                            .padding(.top, 60)
                    } else {
                        LazyVStack(spacing: 14) {
                            ForEach(model.calendars) { calendar in
                                NavigationLink(value: calendar.id) {
                                    CalendarCard(calendar: calendar, userId: user.id)
                                }
                                .buttonStyle(.plain)
                                .contextMenu { removeButton(for: calendar) }
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
                .animation(.easeInOut, value: network.isConnected)
            }
            .background(NightBackground())
            .navigationTitle("Calendars")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Join nearby", systemImage: "antenna.radiowaves.left.and.right") {
                        showingJoinNearby = true
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("New calendar", systemImage: "plus") {
                        showingNewCalendar = true
                    }
                }
            }
            .navigationDestination(for: String.self) { calendarId in
                if let calendar = model.calendar(id: calendarId) {
                    CalendarView(calendar: calendar, user: user)
                } else {
                    ContentUnavailableView("Calendar unavailable", systemImage: "calendar.badge.exclamationmark",
                                           description: Text("It may have been deleted or you were removed from it."))
                }
            }
            .sheet(isPresented: $showingNewCalendar) {
                NewCalendarView(user: user) { calendar in
                    path.append(calendar.id)
                }
            }
            .sheet(isPresented: $showingJoinNearby) {
                NearbyJoinView(user: user)
            }
            .confirmationDialog(removalTitle, isPresented: Binding(
                get: { pendingRemoval != nil },
                set: { if !$0 { pendingRemoval = nil } }
            ), titleVisibility: .visible) {
                if let calendar = pendingRemoval {
                    Button(calendar.ownerId == user.id ? "Delete for everyone" : "Leave calendar", role: .destructive) {
                        Task { await model.remove(calendar, user: user, repository: session.repository) }
                    }
                }
            } message: {
                Text(pendingRemoval?.ownerId == user.id
                     ? "All events will be removed for every member. This can't be undone."
                     : "You'll stop seeing its events. A member can invite you again.")
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Date.now.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.secondaryText)
            Text("\(greeting), \(user.firstName)")
                .font(.system(.title2, design: .rounded, weight: .bold))
                .foregroundStyle(.white)
        }
        .padding(.top, 4)
    }

    private var greeting: String {
        switch Calendar.current.component(.hour, from: .now) {
        case 5..<12: "Good morning"
        case 12..<18: "Good afternoon"
        default: "Good evening"
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            ContentUnavailableView {
                Label("No calendars yet", systemImage: "calendar.badge.plus")
            } description: {
                Text("Create a calendar for your team, family or a trip, then invite people to plan together.")
            }
            Button("Create a calendar") { showingNewCalendar = true }
                .buttonStyle(.primary)
                .frame(maxWidth: 260)
        }
        .padding(.top, 40)
    }

    @ViewBuilder
    private func removeButton(for calendar: SharedCalendar) -> some View {
        if calendar.ownerId == user.id {
            Button("Delete calendar", systemImage: "trash", role: .destructive) { pendingRemoval = calendar }
        } else {
            Button("Leave calendar", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) { pendingRemoval = calendar }
        }
    }

    private var removalTitle: String {
        guard let calendar = pendingRemoval else { return "" }
        return calendar.ownerId == user.id ? "Delete “\(calendar.name)”?" : "Leave “\(calendar.name)”?"
    }
}

struct CalendarCard: View {
    var calendar: SharedCalendar
    var userId: String

    var body: some View {
        HStack(spacing: 16) {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(calendar.color.color.gradient)
                .frame(width: 52, height: 52)
                .overlay {
                    Text(String(calendar.name.prefix(1)).uppercased())
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .foregroundStyle(.white)
                }

            VStack(alignment: .leading, spacing: 6) {
                Text(calendar.name)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                HStack(spacing: 8) {
                    AvatarStack(names: calendar.sortedMembers.map(\.member.name), size: 22)
                    Text(calendar.memberIds.count == 1 ? "Just you" : "\(calendar.memberIds.count) members")
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                }
            }

            Spacer(minLength: 0)

            if calendar.ownerId == userId {
                Image(systemName: "crown.fill")
                    .font(.caption)
                    .foregroundStyle(Theme.moon)
                    .accessibilityLabel("You own this calendar")
            }
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.secondaryText)
        }
        .glassCard()
        .contentShape(Rectangle())
    }
}
