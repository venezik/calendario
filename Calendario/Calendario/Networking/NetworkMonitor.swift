//
//  NetworkMonitor.swift
//  Calendario
//

import Foundation
import Network

/// Publishes the device's connectivity using `NWPathMonitor` (Network framework),
/// so screens can show an offline banner and fall back to the Core Data cache.
@MainActor
final class NetworkMonitor: ObservableObject {
    static let shared = NetworkMonitor()

    enum Interface: String {
        case wifi = "Wi-Fi"
        case cellular = "Cellular"
        case wired = "Ethernet"
        case other = "Other"
        case none = "None"
    }

    @Published private(set) var isConnected = true
    @Published private(set) var interface: Interface = .other
    @Published private(set) var isExpensive = false

    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "Calendario.NetworkMonitor")

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let connected = path.status == .satisfied
            let interface: Interface
            if !connected { interface = .none }
            else if path.usesInterfaceType(.wifi) { interface = .wifi }
            else if path.usesInterfaceType(.cellular) { interface = .cellular }
            else if path.usesInterfaceType(.wiredEthernet) { interface = .wired }
            else { interface = .other }
            let expensive = path.isExpensive

            Task { @MainActor in
                self?.isConnected = connected
                self?.interface = interface
                self?.isExpensive = expensive
            }
        }
        monitor.start(queue: queue)
    }

    deinit {
        monitor.cancel()
    }
}
