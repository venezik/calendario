//
//  MonthGridView.swift
//  Calendario
//

import SwiftUI

struct MonthGridView: View {
    @ObservedObject var model: CalendarViewViewModel
    var tint: Color

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 16) {
                Text(model.monthTitle)
                    .font(.system(.title3, design: .rounded, weight: .bold))
                    .foregroundStyle(.white)
                    .contentTransition(.numericText())
                Spacer()
                Button("Today") {
                    withAnimation(.snappy) { model.goToToday() }
                }
                .font(.subheadline.weight(.semibold))
                Button {
                    withAnimation(.snappy) { model.showMonth(offset: -1) }
                } label: {
                    Image(systemName: "chevron.left")
                }
                .accessibilityLabel("Previous month")
                Button {
                    withAnimation(.snappy) { model.showMonth(offset: 1) }
                } label: {
                    Image(systemName: "chevron.right")
                }
                .accessibilityLabel("Next month")
            }
            .font(.body.weight(.semibold))
            .foregroundStyle(tint)

            HStack(spacing: 4) {
                ForEach(Array(model.weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.secondaryText)
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(Array(model.monthDays.enumerated()), id: \.offset) { _, day in
                    if let day {
                        DayCell(date: day,
                                isSelected: Calendar.current.isDate(day, inSameDayAs: model.selectedDate),
                                events: model.events(on: day),
                                holidays: model.holidays(on: day),
                                tint: tint)
                            .onTapGesture { model.select(day) }
                    } else {
                        Color.clear.frame(height: 46)
                    }
                }
            }
            .id(model.displayedMonth)
            .transition(.opacity)
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 30)
                .onEnded { value in
                    guard abs(value.translation.width) > abs(value.translation.height) else { return }
                    withAnimation(.snappy) {
                        model.showMonth(offset: value.translation.width < 0 ? 1 : -1)
                    }
                }
        )
    }
}

struct DayCell: View {
    var date: Date
    var isSelected: Bool
    var events: [CalendarEvent]
    var holidays: [Holiday]
    var tint: Color

    private var isToday: Bool { Calendar.current.isDateInToday(date) }

    var body: some View {
        VStack(spacing: 3) {
            Text(date.formatted(.dateTime.day()))
                .font(.callout.weight(isToday || isSelected ? .bold : .regular))
                .monospacedDigit()
                .foregroundStyle(isSelected ? Theme.skyTop : .white)
                .frame(width: 34, height: 34)
                .background {
                    if isSelected {
                        Circle().fill(tint)
                    } else if isToday {
                        Circle().strokeBorder(tint, lineWidth: 1.5)
                    }
                }

            HStack(spacing: 3) {
                if !holidays.isEmpty {
                    Image(systemName: "sparkle")
                        .font(.system(size: 6, weight: .bold))
                        .foregroundStyle(Theme.moon)
                }
                ForEach(events.prefix(3)) { event in
                    Circle()
                        .fill(event.status == .done ? tint.opacity(0.4) : tint)
                        .frame(width: 5, height: 5)
                }
            }
            .frame(height: 6)
        }
        .frame(maxWidth: .infinity, minHeight: 46)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private var accessibilityText: String {
        var parts = [date.formatted(.dateTime.weekday(.wide).month(.wide).day())]
        if isToday { parts.append("today") }
        if !events.isEmpty { parts.append(events.count == 1 ? "1 event" : "\(events.count) events") }
        parts += holidays.map(\.localName)
        return parts.joined(separator: ", ")
    }
}
