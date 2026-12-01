//
//  ContentView.swift
//  Calendario
//
//  Created by Yaroslav on 8/10/25.
//

import SwiftUI

/// Root view: routes between the splash, sign-in flow and the signed-in app.
struct MainView: View {
    @EnvironmentObject private var session: SessionStore

    var body: some View {
        ZStack {
            switch session.state {
            case .loading:
                SplashView()
                    .transition(.opacity)
            case .signedOut:
                NavigationStack {
                    LoginView()
                }
                .transition(.opacity)
            case .signedIn(let user):
                HomeView(user: user)
                    .id(user.id)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: session.state)
        .preferredColorScheme(.dark)
        .tint(Theme.accent)
    }
}

/// Signed-in shell with the three main tabs.
struct HomeView: View {
    let user: AppUser
    @EnvironmentObject private var session: SessionStore
    @StateObject private var model = MainViewViewModel()

    var body: some View {
        TabView {
            Tab("Calendars", systemImage: "calendar") {
                CalendarListView(user: user)
            }
            Tab("Inbox", systemImage: "tray.fill") {
                InvitationsView(user: user)
            }
            .badge(model.invitations.count)
            Tab("Profile", systemImage: "person.crop.circle.fill") {
                ProfileView(user: user)
            }
        }
        .environmentObject(model)
        .task {
            model.start(user: user, repository: session.repository)
        }
        .alert("Something went wrong", isPresented: Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.errorMessage ?? "")
        }
    }
}

struct SplashView: View {
    var body: some View {
        ZStack {
            NightBackground()
            VStack(spacing: 16) {
                Text("Calendario")
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                ProgressView().tint(Theme.accent)
            }
        }
    }
}

#Preview("Signed in") {
    MainView()
        .environmentObject(SessionStore.preview())
        .environmentObject(NetworkMonitor.shared)
}

#Preview("Signed out") {
    MainView()
        .environmentObject(SessionStore.preview(signedIn: false))
        .environmentObject(NetworkMonitor.shared)
}
