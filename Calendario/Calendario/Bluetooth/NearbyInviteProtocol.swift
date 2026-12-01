//
//  NearbyInviteProtocol.swift
//  Calendario
//
//  "Invite nearby" over Bluetooth Low Energy.
//
//  The member sharing a calendar acts as a BLE *peripheral* (NearbyInviteHost)
//  and advertises a Calendario GATT service with two characteristics:
//
//    • info  (read)  → JSON CalendarInfo: which calendar is on offer and who shares it
//    • join  (write) ← JSON JoinRequest:  the guest's uid, name and email
//
//  The person joining acts as a *central* (NearbyInviteScanner): it scans for
//  the service, connects, reads `info`, and writes `join` when they tap
//  "Ask to join". The host approves on their phone, which adds the guest to
//  the calendar in Firestore; the guest's live calendar list then picks it up.
//  No calendar data travels over Bluetooth beyond the name shown in the list.
//

import CoreBluetooth
import Foundation

enum NearbyInviteProtocol {
    static let serviceUUID = CBUUID(string: "8E3C1F2A-6B4D-4F0E-9A7C-2D5B8E1F4A60")
    static let infoCharacteristicUUID = CBUUID(string: "8E3C1F2A-6B4D-4F0E-9A7C-2D5B8E1F4A61")
    static let joinCharacteristicUUID = CBUUID(string: "8E3C1F2A-6B4D-4F0E-9A7C-2D5B8E1F4A62")

    struct CalendarInfo: Codable, Equatable {
        var calendarId: String
        var calendarName: String
        var color: CalendarColor
        var hostName: String
        var memberCount: Int
    }

    struct JoinRequest: Codable, Equatable, Identifiable {
        var userId: String
        var name: String
        var email: String

        var id: String { userId }
    }

    /// A readable explanation for states other than `.poweredOn`.
    static func message(for state: CBManagerState) -> String? {
        switch state {
        case .poweredOn: nil
        case .poweredOff: "Turn on Bluetooth in Control Center to invite people nearby."
        case .unauthorized: "Calendario doesn't have Bluetooth access. Allow it in Settings › Privacy & Security › Bluetooth."
        case .unsupported: "This device doesn't support Bluetooth LE. (The iOS Simulator has no Bluetooth, so try two iPhones.)"
        case .resetting: "Bluetooth is restarting…"
        case .unknown: nil
        @unknown default: "Bluetooth isn't available."
        }
    }
}
