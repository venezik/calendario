//
//  Components.swift
//  Calendario
//
//  Small reusable pieces shared across screens.
//

import SwiftUI

/// Initials in a colored circle. The color is derived from the name so each
/// person keeps the same color everywhere.
struct AvatarView: View {
    var name: String
    var size: CGFloat = 32

    /// Two initials, or one in small avatars where overlapping would cut the second off.
    private var initials: String {
        let letters = name.split(separator: " ").prefix(size < 28 ? 1 : 2).compactMap(\.first)
        return String(letters).uppercased()
    }

    private var color: Color {
        let palette = CalendarColor.allCases
        let hash = name.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF }
        return palette[hash % palette.count].color
    }

    var body: some View {
        Text(initials.isEmpty ? "?" : initials)
            .font(.system(size: size * 0.4, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(color.gradient, in: Circle())
            .overlay(Circle().strokeBorder(Theme.skyTop.opacity(0.8), lineWidth: size > 30 ? 2 : 1.5))
            .accessibilityLabel(name)
    }
}

/// Overlapping avatars with a "+N" chip when there are more than `limit`.
struct AvatarStack: View {
    var names: [String]
    var size: CGFloat = 26
    var limit = 4

    var body: some View {
        HStack(spacing: -size * 0.32) {
            ForEach(Array(names.prefix(limit).enumerated()), id: \.offset) { _, name in
                AvatarView(name: name, size: size)
            }
            if names.count > limit {
                Text("+\(names.count - limit)")
                    .font(.system(size: size * 0.38, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: size, height: size)
                    .background(Theme.duneDark, in: Circle())
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(names.joined(separator: ", "))
    }
}

struct StatusBadge: View {
    var status: CalendarEvent.Status

    var tint: Color {
        switch status {
        case .todo: Theme.secondaryText
        case .inProgress: CalendarColor.amber.color
        case .done: CalendarColor.teal.color
        }
    }

    var body: some View {
        Label(status.title, systemImage: status.symbol)
            .font(.caption.weight(.semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(tint.opacity(0.15), in: Capsule())
    }
}

struct ChecklistProgressView: View {
    var done: Int
    var total: Int

    var body: some View {
        if total > 0 {
            Label("\(done)/\(total)", systemImage: done == total ? "checklist.checked" : "checklist")
                .font(.caption.monospacedDigit())
                .foregroundStyle(done == total ? CalendarColor.teal.color : Theme.secondaryText)
        }
    }
}

struct OfflineBanner: View {
    var body: some View {
        Label("Offline: showing saved data", systemImage: "wifi.slash")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Theme.skyTop)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Theme.moon, in: Capsule())
            .transition(.move(edge: .top).combined(with: .opacity))
    }
}

struct SectionHeader: View {
    var title: String
    var trailing: String? = nil

    var body: some View {
        HStack {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.secondaryText)
                .textCase(.uppercase)
            Spacer()
            if let trailing {
                Text(trailing)
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryText)
            }
        }
    }
}

extension CalendarEvent {
    /// "9:00 – 10:30 AM", "All day", or "Dec 3, 9:00 AM – Dec 4" for multi-day events.
    var timeRangeText: String {
        if isAllDay { return "All day" }
        let cal = Calendar.current
        if cal.isDate(start, inSameDayAs: end) {
            return (start..<end).formatted(.interval.hour().minute())
        }
        return (start..<end).formatted(.interval.month(.abbreviated).day().hour().minute())
    }
}
