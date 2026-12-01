//
//  CalendarioApp.swift
//  Calendario
//
//  Created by Yaroslav on 8/10/25.
//

import SwiftUI
import FirebaseCore

enum FirebaseSetup {
    private static var attempted = false

    /// Configures Firebase once, if GoogleService-Info.plist is in the bundle.
    /// Without it the app runs on the in-memory demo backend instead of crashing.
    static func configureIfPossible() {
        // A flag rather than `FirebaseApp.app() == nil`: asking for the app before
        // configuring it makes Firebase log a "not yet been configured" warning.
        guard !attempted else { return }
        attempted = true
        guard Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil else {
            print("GoogleService-Info.plist not found: running in demo mode.")
            return
        }
        FirebaseApp.configure()
    }
}

class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        FirebaseSetup.configureIfPossible()
        return true
    }
}

@main
struct CalendarioApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var session: SessionStore
    @StateObject private var network = NetworkMonitor.shared

    init() {
        // App.init runs before the delegate's didFinishLaunching, and the session
        // needs to know whether Firebase is available, so configure here first.
        FirebaseSetup.configureIfPossible()
        _session = StateObject(wrappedValue: SessionStore.makeDefault())
    }

    var body: some Scene {
        WindowGroup {
            MainView()
                .environmentObject(session)
                .environmentObject(network)
        }
    }
}
