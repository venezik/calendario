//
//  EventDetailView.swift
//  Calendario
//

import SwiftUI

struct EventDetailView: View {
    let eventId: String
    let calendar: SharedCalendar
    let user: AppUser
    @ObservedObject var model: CalendarViewViewModel

    @EnvironmentObject private var session: SessionStore
    @StateObject private var detail = EventDetailViewModel()
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var confirmingDelete = false

    private var event: CalendarEvent? {
        model.events.first { $0.id == eventId }
    }

    var body: some View {
        Group {
            if let event {
                content(event)
            } else {
                ContentUnavailableView("Event removed", systemImage: "calendar.badge.minus",
                                       description: Text("Someone may have deleted it."))
            }
        }
        .background(NightBackground(stars: false))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func content(_ event: CalendarEvent) -> some View {
        ScrollView {
            VStack(spacing: 14) {
                header(event)
                if !event.location.isEmpty {
                    weatherCard(event)
                }
                if !event.assigneeIds.isEmpty {
                    assignees(event)
                }
                if !event.checklist.isEmpty {
                    checklist(event)
                }
                if !event.notes.isEmpty {
                    card(title: "Notes") {
                        Text(event.notes)
                            .font(.body)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                Text("Added by \(calendar.memberName(event.createdBy)) · updated \(event.updatedAt.formatted(.relative(presentation: .named)))")
                    .font(.caption)
                    .foregroundStyle(Theme.secondaryText)
                    .padding(.top, 4)
            }
            .padding(16)
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { editing = true }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Delete event", systemImage: "trash", role: .destructive) { confirmingDelete = true }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $editing) {
            EventEditorView(event: event, isNew: false, calendar: calendar)
        }
        .confirmationDialog("Delete “\(event.title)”?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete for everyone", role: .destructive) {
                Task {
                    await model.delete(event, repository: session.repository)
                    dismiss()
                }
            }
        } message: {
            Text("It will disappear from \(calendar.name) for all members.")
        }
        .task(id: "\(event.location)|\(event.start.timeIntervalSince1970)") {
            await detail.loadForecast(for: event)
        }
    }

    // MARK: Sections

    private func header(_ event: CalendarEvent) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(calendar.name, systemImage: "circle.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(calendar.color.color)
                .labelStyle(TightLabelStyle())

            Text(event.title)
                .font(.system(.title2, design: .rounded, weight: .bold))
                .foregroundStyle(.white)

            VStack(alignment: .leading, spacing: 4) {
                Text(event.start.formatted(.dateTime.weekday(.wide).month(.wide).day().year()))
                    .font(.subheadline.weight(.semibold))
                Text(event.timeRangeText)
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryText)
            }
            .foregroundStyle(.white)

            Menu {
                ForEach(CalendarEvent.Status.allCases) { status in
                    Button(status.title, systemImage: status.symbol) {
                        Task { await model.move(eventId: event.id, to: status, repository: session.repository) }
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    StatusBadge(status: event.status)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2)
                        .foregroundStyle(Theme.secondaryText)
                }
            }
            .accessibilityLabel("Status: \(event.status.title). Double-tap to change.")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private func weatherCard(_ event: CalendarEvent) -> some View {
        card(title: "Location & weather") {
            VStack(alignment: .leading, spacing: 12) {
                Label(event.location, systemImage: "mappin.and.ellipse")
                    .foregroundStyle(.white)
                switch detail.forecast {
                case .idle:
                    EmptyView()
                case .loading:
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("Checking the forecast…").font(.footnote).foregroundStyle(Theme.secondaryText)
                    }
                case .loaded(let forecast):
                    HStack(spacing: 14) {
                        Image(systemName: forecast.symbol)
                            .symbolRenderingMode(.multicolor)
                            .font(.system(size: 34))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(forecast.summary) · \(Int(forecast.high.rounded()))\(forecast.unit) / \(Int(forecast.low.rounded()))\(forecast.unit)")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                            HStack(spacing: 8) {
                                if let rain = forecast.precipitationChance {
                                    Label("\(rain)%", systemImage: "drop.fill")
                                }
                                Text(forecast.placeName)
                            }
                            .font(.caption)
                            .foregroundStyle(Theme.secondaryText)
                        }
                    }
                case .unavailable(let reason):
                    Label(reason, systemImage: "cloud.slash")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func assignees(_ event: CalendarEvent) -> some View {
        card(title: "Assigned to") {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(event.assigneeIds, id: \.self) { uid in
                    HStack(spacing: 10) {
                        AvatarView(name: calendar.memberName(uid), size: 30)
                        Text(uid == user.id ? "\(calendar.memberName(uid)) (you)" : calendar.memberName(uid))
                            .foregroundStyle(.white)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func checklist(_ event: CalendarEvent) -> some View {
        let progress = event.checklistProgress
        return card(title: "Checklist", trailing: "\(progress.done)/\(progress.total)") {
            VStack(alignment: .leading, spacing: 12) {
                ProgressView(value: Double(progress.done), total: Double(max(progress.total, 1)))
                    .tint(calendar.color.color)
                ForEach(event.checklist) { item in
                    Button {
                        Task { await model.toggleChecklistItem(item.id, in: event.id, repository: session.repository) }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: item.isDone ? "checkmark.square.fill" : "square")
                                .foregroundStyle(item.isDone ? calendar.color.color : Theme.secondaryText)
                                .font(.title3)
                            Text(item.title)
                                .foregroundStyle(item.isDone ? Theme.secondaryText : .white)
                                .strikethrough(item.isDone)
                            Spacer()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(item.isDone ? .isSelected : [])
                }
            }
            .sensoryFeedback(.success, trigger: progress.done == progress.total && progress.total > 0)
        }
    }

    private func card<Content: View>(title: String, trailing: String? = nil, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: title, trailing: trailing)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }
}

private struct TightLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon.font(.system(size: 8))
            configuration.title
        }
    }
}
