//
//  ProfileView.swift
//  Calendario
//
//  Created by Yaroslav on 8/10/25.
//

import SwiftUI

struct ProfileView: View {
    let user: AppUser

    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var network: NetworkMonitor
    @StateObject private var viewModel = ProfileViewViewModel()

    @AppStorage(Preferences.holidayCountryKey) private var countryCode = Preferences.defaultCountryCode
    @AppStorage(Preferences.showHolidaysKey) private var showHolidays = true
    @State private var confirmingSignOut = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 10) {
                        AvatarView(name: user.name, size: 84)
                        Text(user.name)
                            .font(.system(.title2, design: .rounded, weight: .bold))
                            .foregroundStyle(.white)
                        Text(user.email)
                            .font(.subheadline)
                            .foregroundStyle(Theme.secondaryText)
                        Text("Member since \(user.joined.formatted(.dateTime.month(.wide).year()))")
                            .font(.caption)
                            .foregroundStyle(Theme.secondaryText)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .listRowBackground(Color.clear)
                }

                Section {
                    Toggle("Show public holidays", isOn: $showHolidays)
                    NavigationLink {
                        CountryPickerView(viewModel: viewModel, selection: $countryCode)
                    } label: {
                        LabeledContent("Country") {
                            Text(countryLabel)
                        }
                    }
                    .disabled(!showHolidays)
                } header: {
                    Text("Holidays")
                } footer: {
                    Text("Loaded from the Nager.Date public holiday API and saved on this device.")
                }
                .nightRow()

                Section("Connection") {
                    HStack {
                        Text("Network")
                        Spacer()
                        HStack(spacing: 6) {
                            Image(systemName: network.isConnected ? "wifi" : "wifi.slash")
                            Text(network.isConnected ? "Online · \(network.interface.rawValue)" : "Offline")
                        }
                        .foregroundStyle(network.isConnected ? CalendarColor.teal.color : CalendarColor.coral.color)
                    }
                    LabeledContent("Sync", value: session.mode == .firebase ? "Firebase" : "Demo (this device only)")
                }
                .nightRow()

                Section {
                    LabeledContent("Calendars", value: "\(viewModel.cacheStats.calendars)")
                    LabeledContent("Events", value: "\(viewModel.cacheStats.events)")
                    LabeledContent("Holidays", value: "\(viewModel.cacheStats.holidays)")
                    Button("Clear saved data", role: .destructive) {
                        LocalCache.shared.clearAll()
                        viewModel.refreshStats()
                    }
                } header: {
                    Text("Offline storage")
                } footer: {
                    Text("A Core Data copy of your calendars so they open instantly and work offline. It refills the next time you're online.")
                }
                .nightRow()

                Section {
                    Button("Sign out", role: .destructive) { confirmingSignOut = true }
                        .frame(maxWidth: .infinity)
                }
                .nightRow()
            }
            .nightListBackground()
            .navigationTitle("Profile")
            .onAppear(perform: viewModel.refreshStats)
            .task { await viewModel.loadCountries() }
            .confirmationDialog("Sign out of Calendario?", isPresented: $confirmingSignOut, titleVisibility: .visible) {
                Button("Sign out", role: .destructive) { session.signOut() }
            } message: {
                Text("Saved data on this device will be cleared.")
            }
        }
    }

    private var countryLabel: String {
        if let country = viewModel.country(for: countryCode) {
            return "\(country.flag) \(country.name)"
        }
        return countryCode
    }
}

struct CountryPickerView: View {
    @ObservedObject var viewModel: ProfileViewViewModel
    @Binding var selection: String
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private var filtered: [HolidayCountry] {
        guard !query.isEmpty else { return viewModel.countries }
        return viewModel.countries.filter {
            $0.name.localizedCaseInsensitiveContains(query) || $0.countryCode.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        List {
            if viewModel.isLoadingCountries {
                ProgressView().frame(maxWidth: .infinity)
            } else if let error = viewModel.countriesError {
                ContentUnavailableView {
                    Label("Couldn't load countries", systemImage: "wifi.exclamationmark")
                } description: {
                    Text(error)
                } actions: {
                    Button("Try again") { Task { await viewModel.loadCountries() } }
                }
            }
            ForEach(filtered) { country in
                Button {
                    selection = country.countryCode
                    dismiss()
                } label: {
                    HStack {
                        Text(country.flag)
                        Text(country.name).foregroundStyle(.white)
                        Spacer()
                        if country.countryCode == selection {
                            Image(systemName: "checkmark").foregroundStyle(Theme.accent)
                        }
                    }
                }
                .nightRow()
            }
        }
        .nightListBackground()
        .searchable(text: $query, prompt: "Search countries")
        .navigationTitle("Holiday country")
        .navigationBarTitleDisplayMode(.inline)
        .task { await viewModel.loadCountries() }
    }
}
