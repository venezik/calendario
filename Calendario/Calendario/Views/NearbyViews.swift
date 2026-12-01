//
//  NearbyViews.swift
//  Calendario
//
//  Screens for inviting and joining over Bluetooth LE.
//

import SwiftUI

/// Animated rings that pulse outward while Bluetooth is active.
struct RadarPulse: View {
    var color: Color
    var systemImage: String
    var isActive: Bool

    var body: some View {
        ZStack {
            if isActive {
                TimelineView(.animation) { timeline in
                    let t = timeline.date.timeIntervalSinceReferenceDate
                    ZStack {
                        ForEach(0..<3) { ring in
                            let progress = (t / 2.4 + Double(ring) / 3).truncatingRemainder(dividingBy: 1)
                            Circle()
                                .stroke(color.opacity(1 - progress), lineWidth: 2)
                                .scaleEffect(0.35 + progress * 0.65)
                        }
                    }
                }
            } else {
                Circle().stroke(color.opacity(0.25), lineWidth: 2).scaleEffect(0.6)
            }
            Circle()
                .fill(color.gradient)
                .frame(width: 64, height: 64)
                .overlay {
                    Image(systemName: systemImage)
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.white)
                }
        }
        .frame(width: 180, height: 180)
        .accessibilityHidden(true)
    }
}

// MARK: - Host

/// Shown to a member who is sharing a calendar with people in the same room.
struct NearbyHostView: View {
    let calendar: SharedCalendar
    let user: AppUser

    @EnvironmentObject private var session: SessionStore
    @StateObject private var host: NearbyInviteHost
    @Environment(\.dismiss) private var dismiss

    init(calendar: SharedCalendar, user: AppUser) {
        self.calendar = calendar
        self.user = user
        _host = StateObject(wrappedValue: NearbyInviteHost(calendar: calendar, host: user))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    RadarPulse(color: calendar.color.color, systemImage: "antenna.radiowaves.left.and.right",
                               isActive: host.status == .advertising)

                    VStack(spacing: 6) {
                        Text("Sharing “\(calendar.name)”")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white)
                        Text(statusText)
                            .font(.subheadline)
                            .foregroundStyle(Theme.secondaryText)
                            .multilineTextAlignment(.center)
                    }

                    if !host.requests.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            SectionHeader(title: "Wants to join")
                            ForEach(host.requests) { request in
                                HStack(spacing: 12) {
                                    AvatarView(name: request.name, size: 40)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(request.name).font(.headline).foregroundStyle(.white)
                                        Text(request.email).font(.caption).foregroundStyle(Theme.secondaryText)
                                    }
                                    Spacer()
                                    Button {
                                        host.decline(request)
                                    } label: {
                                        Image(systemName: "xmark")
                                            .frame(width: 36, height: 36)
                                            .background(Theme.card, in: Circle())
                                    }
                                    .foregroundStyle(.white)
                                    .accessibilityLabel("Decline \(request.name)")
                                    Button {
                                        Task { await host.approve(request, repository: session.repository) }
                                    } label: {
                                        Image(systemName: "checkmark")
                                            .frame(width: 36, height: 36)
                                            .background(Theme.accentGradient, in: Circle())
                                    }
                                    .foregroundStyle(Theme.skyTop)
                                    .accessibilityLabel("Add \(request.name)")
                                }
                                .glassCard(cornerRadius: 16, padding: 12)
                                .transition(.scale.combined(with: .opacity))
                            }
                        }
                    }

                    if !host.approvedNames.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            SectionHeader(title: "Added")
                            ForEach(host.approvedNames, id: \.self) { name in
                                Label(name, systemImage: "checkmark.circle.fill")
                                    .foregroundStyle(CalendarColor.teal.color)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if let error = host.errorMessage {
                        Text(error).font(.footnote).foregroundStyle(CalendarColor.coral.color)
                    }

                    if session.mode == .demo {
                        Text("Demo mode: people you add are only saved on this phone. Add Firebase to share between devices.")
                            .font(.footnote)
                            .foregroundStyle(Theme.secondaryText)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(24)
                .animation(.spring(duration: 0.35), value: host.requests)
            }
            .background(NightBackground())
            .navigationTitle("Invite nearby")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear { host.start() }
            .onDisappear { host.stop() }
            .sensoryFeedback(.impact, trigger: host.requests.count)
        }
    }

    private var statusText: String {
        switch host.status {
        case .idle, .starting:
            "Starting Bluetooth…"
        case .advertising:
            "Ask the people next to you to open Calendario and tap Join nearby on the Calendars tab. Keep this screen open."
        case .unavailable(let message):
            message
        }
    }
}

// MARK: - Guest

/// Lets someone find calendars being shared nearby and ask to join.
struct NearbyJoinView: View {
    let user: AppUser

    @EnvironmentObject private var model: MainViewViewModel
    @StateObject private var scanner = NearbyInviteScanner()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    RadarPulse(color: Theme.accentDeep, systemImage: "dot.radiowaves.left.and.right",
                               isActive: scanner.status == .scanning)

                    VStack(spacing: 6) {
                        Text("Join a calendar nearby")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white)
                        Text(statusText)
                            .font(.subheadline)
                            .foregroundStyle(Theme.secondaryText)
                            .multilineTextAlignment(.center)
                    }

                    ForEach(scanner.hosts) { host in
                        hostCard(host)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .padding(24)
                .animation(.spring(duration: 0.35), value: scanner.hosts)
            }
            .background(NightBackground())
            .navigationTitle("Join nearby")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear { scanner.start() }
            .onDisappear { scanner.stop() }
        }
    }

    private var statusText: String {
        switch scanner.status {
        case .idle:
            "Starting Bluetooth…"
        case .scanning:
            scanner.hosts.isEmpty
                ? "Looking for people sharing a calendar. Ask them to open the calendar and choose Invite nearby."
                : "Tap a calendar to ask to join. The person sharing it approves you on their phone."
        case .unavailable(let message):
            message
        }
    }

    @ViewBuilder
    private func hostCard(_ host: NearbyInviteScanner.Host) -> some View {
        let joined = host.info.map { info in model.calendars.contains { $0.id == info.calendarId } } ?? false

        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill((host.info?.color.color ?? Theme.duneLight).gradient)
                .frame(width: 46, height: 46)
                .overlay {
                    if host.info == nil {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: "calendar").foregroundStyle(.white)
                    }
                }

            VStack(alignment: .leading, spacing: 3) {
                Text(host.info?.calendarName ?? "Connecting…")
                    .font(.headline)
                    .foregroundStyle(.white)
                Text(host.info.map { "Shared by \($0.hostName) · \(host.proximity)" } ?? host.proximity)
                    .font(.caption)
                    .foregroundStyle(Theme.secondaryText)
            }

            Spacer()

            if joined {
                Label("Joined", systemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(CalendarColor.teal.color)
            } else {
                switch host.state {
                case .connecting:
                    EmptyView()
                case .ready:
                    Button("Ask to join") { scanner.requestJoin(hostId: host.id, as: user) }
                        .font(.subheadline.weight(.semibold))
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.accent)
                        .foregroundStyle(Theme.skyTop)
                case .requesting:
                    ProgressView()
                case .requested:
                    Text("Waiting for approval…")
                        .font(.caption)
                        .foregroundStyle(Theme.moon)
                case .failed(let reason):
                    Text(reason)
                        .font(.caption)
                        .foregroundStyle(CalendarColor.coral.color)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 120)
                }
            }
        }
        .glassCard(cornerRadius: 16, padding: 12)
        .sensoryFeedback(.success, trigger: joined)
    }
}
