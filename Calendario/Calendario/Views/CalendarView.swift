//
//  CalendarView.swift
//  Calendario
//
//  Created by Yaroslav on 8/10/25.
//

import SwiftUI

struct EventRoute: Hashable {
    let eventId: String
}

/// One shared calendar, shown as a month grid with a day agenda or as a
/// Trello-style board grouped by status.
struct CalendarView: View {
    let calendar: SharedCalendar
    let user: AppUser

    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var network: NetworkMonitor
    @StateObject private var model: CalendarViewViewModel

    @AppStorage(Preferences.calendarModeKey) private var mode: CalendarViewViewModel.Mode = .month
    @AppStorage(Preferences.holidayCountryKey) private var countryCode = Preferences.defaultCountryCode
    @AppStorage(Preferences.showHolidaysKey) private var showHolidays = true

    @State private var editor: EditorItem?
    @State private var showingInvite = false
    @State private var showingNearby = false

    struct EditorItem: Identifiable {
        let id = UUID()
        var event: CalendarEvent
        var isNew: Bool
    }

    init(calendar: SharedCalendar, user: AppUser) {
        self.calendar = calendar
        self.user = user
        _model = StateObject(wrappedValue: CalendarViewViewModel(calendarId: calendar.id))
    }

    var body: some View {
        VStack(spacing: 12) {
            Picker("View", selection: $mode) {
                ForEach(CalendarViewViewModel.Mode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 20)

            if !network.isConnected {
                OfflineBanner()
            }

            switch mode {
            case .month:
                ScrollView {
                    VStack(spacing: 20) {
                        MonthGridView(model: model, tint: calendar.color.color)
                            .glassCard(padding: 14)
                        DayAgendaView(model: model, calendar: calendar, user: user)
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 96)
                }
            case .board:
                BoardView(model: model, calendar: calendar)
            }
        }
        .padding(.top, 8)
        .background(NightBackground(stars: false))
        .navigationTitle(calendar.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Invite by email", systemImage: "envelope") { showingInvite = true }
                    Button("Invite nearby", systemImage: "antenna.radiowaves.left.and.right") { showingNearby = true }
                } label: {
                    AvatarStack(names: calendar.sortedMembers.map(\.member.name), size: 26, limit: 3)
                }
                .accessibilityLabel("Members and invites")
            }
        }
        .overlay(alignment: .bottomTrailing) {
            Button {
                editor = EditorItem(event: .new(in: calendar.id, on: model.selectedDate, by: user.id), isNew: true)
            } label: {
                Image(systemName: "plus")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Theme.skyTop)
                    .frame(width: 60, height: 60)
                    .background(Theme.accentGradient, in: Circle())
                    .shadow(color: Theme.accentDeep.opacity(0.5), radius: 12, y: 6)
            }
            .padding(24)
            .accessibilityLabel("New event")
        }
        .navigationDestination(for: EventRoute.self) { route in
            EventDetailView(eventId: route.eventId, calendar: calendar, user: user, model: model)
        }
        .sheet(item: $editor) { item in
            EventEditorView(event: item.event, isNew: item.isNew, calendar: calendar)
        }
        .sheet(isPresented: $showingInvite) {
            InviteView(calendar: calendar, user: user)
        }
        .sheet(isPresented: $showingNearby) {
            NearbyHostView(calendar: calendar, user: user)
        }
        .task {
            model.start(repository: session.repository)
        }
        .task(id: holidayKey) {
            await model.loadHolidays(countryCode: countryCode, enabled: showHolidays)
        }
        .animation(.easeInOut(duration: 0.25), value: mode)
        .sensoryFeedback(.selection, trigger: model.selectedDate)
    }

    private var holidayKey: String {
        "\(countryCode)-\(showHolidays)-\(Calendar.current.component(.year, from: model.displayedMonth))"
    }
}

// MARK: - Day agenda

struct DayAgendaView: View {
    @ObservedObject var model: CalendarViewViewModel
    let calendar: SharedCalendar
    let user: AppUser
    @EnvironmentObject private var session: SessionStore

    var body: some View {
        let day = model.selectedDate
        let events = model.events(on: day)
        let holidays = model.holidays(on: day)

        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(day.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                    .font(.headline)
                    .foregroundStyle(.white)
                Spacer()
                if Calendar.current.isDateInToday(day) {
                    Text("Today")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(calendar.color.color)
                }
            }

            ForEach(holidays) { holiday in
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(holiday.localName).font(.subheadline.weight(.semibold))
                        if holiday.localName != holiday.name {
                            Text(holiday.name).font(.caption).foregroundStyle(Theme.secondaryText)
                        }
                    }
                } icon: {
                    Image(systemName: "sparkles").foregroundStyle(Theme.moon)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassCard(cornerRadius: 14, padding: 12)
            }

            if events.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "moon.stars")
                        .font(.title2)
                        .foregroundStyle(Theme.secondaryText)
                    Text("Nothing planned")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                    Text("Tap + to add an event for this day.")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
            } else {
                ForEach(events) { event in
                    NavigationLink(value: EventRoute(eventId: event.id)) {
                        EventRow(event: event, calendar: calendar)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Section("Move to") {
                            ForEach(CalendarEvent.Status.allCases) { status in
                                Button(status.title, systemImage: status.symbol) {
                                    Task { await model.move(eventId: event.id, to: status, repository: session.repository) }
                                }
                                .disabled(event.status == status)
                            }
                        }
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            Task { await model.delete(event, repository: session.repository) }
                        }
                    }
                }
            }
        }
        .animation(.easeInOut(duration: 0.2), value: day)
    }
}

struct EventRow: View {
    var event: CalendarEvent
    var calendar: SharedCalendar

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .trailing, spacing: 2) {
                if event.isAllDay {
                    Text("All day").font(.caption.weight(.semibold))
                } else {
                    Text(event.start.formatted(date: .omitted, time: .shortened)).font(.caption.weight(.semibold))
                    Text(event.end.formatted(date: .omitted, time: .shortened)).font(.caption2).foregroundStyle(Theme.secondaryText)
                }
            }
            .foregroundStyle(.white)
            .frame(width: 62, alignment: .trailing)

            Capsule()
                .fill(calendar.color.color)
                .frame(width: 4)

            VStack(alignment: .leading, spacing: 6) {
                Text(event.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .strikethrough(event.status == .done, color: Theme.secondaryText)
                    .lineLimit(2)
                if !event.location.isEmpty {
                    Label(event.location, systemImage: "mappin.and.ellipse")
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                        .lineLimit(1)
                }
                HStack(spacing: 10) {
                    StatusBadge(status: event.status)
                    ChecklistProgressView(done: event.checklistProgress.done, total: event.checklistProgress.total)
                    Spacer(minLength: 0)
                    AvatarStack(names: event.assigneeIds.map(calendar.memberName), size: 22, limit: 3)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .glassCard(cornerRadius: 16, padding: 12)
        .contentShape(Rectangle())
    }
}

#Preview {
    let session = SessionStore.preview()
    return NavigationStack {
        CalendarView(
            calendar: SharedCalendar(id: "demo-design", name: "Design Team", color: .violet, ownerId: "demo-user",
                                     memberIds: ["demo-user"], members: ["demo-user": .init(name: "Alex Rivera", email: "a@b.c", role: .owner)],
                                     createdAt: .now),
            user: AppUser(id: "demo-user", name: "Alex Rivera", email: "a@b.c", joined: .now))
    }
    .environmentObject(session)
    .environmentObject(NetworkMonitor.shared)
    .preferredColorScheme(.dark)
}
