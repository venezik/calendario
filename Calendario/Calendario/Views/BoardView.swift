//
//  BoardView.swift
//  Calendario
//

import SwiftUI

/// Trello-style board: one column per status. Drag a card to another column
/// to change its status (or long-press for a "Move to" menu).
struct BoardView: View {
    @ObservedObject var model: CalendarViewViewModel
    let calendar: SharedCalendar
    @EnvironmentObject private var session: SessionStore
    @State private var targetedColumn: CalendarEvent.Status?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 14) {
                ForEach(CalendarEvent.Status.allCases) { status in
                    column(for: status)
                }
            }
            .scrollTargetLayout()
            .padding(.horizontal, 16)
            .padding(.bottom, 96)
        }
        .scrollTargetBehavior(.viewAligned)
        .sensoryFeedback(.impact(weight: .medium), trigger: model.events.map(\.status))
    }

    private func column(for status: CalendarEvent.Status) -> some View {
        let events = model.events(with: status)
        let isTargeted = targetedColumn == status

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: status.symbol)
                    .foregroundStyle(StatusBadge(status: status).tint)
                Text(status.title)
                    .font(.headline)
                    .foregroundStyle(.white)
                Text("\(events.count)")
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundStyle(Theme.secondaryText)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Theme.card, in: Capsule())
                Spacer()
            }

            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(events) { event in
                        NavigationLink(value: EventRoute(eventId: event.id)) {
                            BoardCard(event: event, calendar: calendar)
                        }
                        .buttonStyle(.plain)
                        .draggable(event.id) {
                            BoardCard(event: event, calendar: calendar)
                                .frame(width: 260)
                        }
                        .contextMenu {
                            ForEach(CalendarEvent.Status.allCases.filter { $0 != event.status }) { target in
                                Button("Move to \(target.title)", systemImage: target.symbol) {
                                    Task { await model.move(eventId: event.id, to: target, repository: session.repository) }
                                }
                            }
                        }
                    }

                    if events.isEmpty {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                            .foregroundStyle(Theme.cardStroke)
                            .frame(height: 80)
                            .overlay {
                                Text("Drop cards here")
                                    .font(.footnote)
                                    .foregroundStyle(Theme.secondaryText)
                            }
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .frame(width: 290)
        .frame(maxHeight: .infinity, alignment: .top)
        .padding(14)
        .background(isTargeted ? calendar.color.color.opacity(0.18) : Theme.card,
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
            .strokeBorder(isTargeted ? calendar.color.color : Theme.cardStroke, lineWidth: isTargeted ? 2 : 1))
        .animation(.easeInOut(duration: 0.15), value: isTargeted)
        .dropDestination(for: String.self) { ids, _ in
            for id in ids {
                Task { await model.move(eventId: id, to: status, repository: session.repository) }
            }
            return !ids.isEmpty
        } isTargeted: { targeted in
            if targeted {
                targetedColumn = status
            } else if targetedColumn == status {
                targetedColumn = nil
            }
        }
    }
}

struct BoardCard: View {
    var event: CalendarEvent
    var calendar: SharedCalendar

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Capsule()
                .fill(calendar.color.color)
                .frame(width: 36, height: 5)
            Text(event.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.leading)
                .lineLimit(3)
            Label(event.isAllDay
                  ? event.start.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
                  : event.start.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().hour().minute()),
                  systemImage: "calendar")
                .font(.caption)
                .foregroundStyle(event.end < .now && event.status != .done ? CalendarColor.coral.color : Theme.secondaryText)
            HStack {
                ChecklistProgressView(done: event.checklistProgress.done, total: event.checklistProgress.total)
                Spacer(minLength: 0)
                AvatarStack(names: event.assigneeIds.map(calendar.memberName), size: 22, limit: 3)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Theme.skyTop.opacity(0.65), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.cardStroke))
        .contentShape(.dragPreview, RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
