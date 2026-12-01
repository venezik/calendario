//
//  NearbyInviteHost.swift
//  Calendario
//
//  BLE peripheral side of "Invite nearby": advertises one calendar and
//  collects join requests written by nearby guests.
//

import CoreBluetooth
import Foundation

final class NearbyInviteHost: NSObject, ObservableObject {
    enum Status: Equatable {
        case idle
        case starting
        case advertising
        case unavailable(String)
    }

    @Published private(set) var status: Status = .idle
    @Published private(set) var requests: [NearbyInviteProtocol.JoinRequest] = []
    @Published private(set) var approvedNames: [String] = []
    @Published var errorMessage: String?

    private let calendar: SharedCalendar
    private let infoData: Data
    private var manager: CBPeripheralManager?

    init(calendar: SharedCalendar, host: AppUser) {
        self.calendar = calendar
        let info = NearbyInviteProtocol.CalendarInfo(
            calendarId: calendar.id,
            calendarName: calendar.name,
            color: calendar.color,
            hostName: host.name,
            memberCount: calendar.memberIds.count
        )
        self.infoData = (try? JSONEncoder().encode(info)) ?? Data()
        super.init()
    }

    /// Creating the manager triggers the Bluetooth permission prompt the first time.
    func start() {
        guard manager == nil else { return }
        status = .starting
        manager = CBPeripheralManager(delegate: self, queue: .main)
    }

    func stop() {
        manager?.stopAdvertising()
        manager?.removeAllServices()
        manager?.delegate = nil
        manager = nil
        status = .idle
    }

    @MainActor
    func approve(_ request: NearbyInviteProtocol.JoinRequest, repository: CalendarRepository) async {
        let guest = AppUser(id: request.userId, name: request.name, email: request.email, joined: .now)
        do {
            try await repository.addMember(guest, to: calendar.id)
            requests.removeAll { $0.id == request.id }
            approvedNames.append(request.name)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func decline(_ request: NearbyInviteProtocol.JoinRequest) {
        requests.removeAll { $0.id == request.id }
    }

    private func publishService() {
        guard let manager else { return }
        let info = CBMutableCharacteristic(
            type: NearbyInviteProtocol.infoCharacteristicUUID,
            properties: [.read],
            value: nil,                       // served on demand in didReceiveRead
            permissions: [.readable]
        )
        let join = CBMutableCharacteristic(
            type: NearbyInviteProtocol.joinCharacteristicUUID,
            properties: [.write],
            value: nil,
            permissions: [.writeable]
        )
        let service = CBMutableService(type: NearbyInviteProtocol.serviceUUID, primary: true)
        service.characteristics = [info, join]
        manager.removeAllServices()
        manager.add(service)
    }
}

extension NearbyInviteHost: CBPeripheralManagerDelegate {
    func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
        if peripheral.state == .poweredOn {
            publishService()
        } else if let message = NearbyInviteProtocol.message(for: peripheral.state) {
            status = .unavailable(message)
        }
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didAdd service: CBService, error: Error?) {
        if let error {
            status = .unavailable(error.localizedDescription)
            return
        }
        peripheral.startAdvertising([
            CBAdvertisementDataServiceUUIDsKey: [NearbyInviteProtocol.serviceUUID],
            CBAdvertisementDataLocalNameKey: "Calendario",
        ])
    }

    func peripheralManagerDidStartAdvertising(_ peripheral: CBPeripheralManager, error: Error?) {
        status = error.map { .unavailable($0.localizedDescription) } ?? .advertising
    }

    /// Serves the calendar info, honoring the offset for long reads.
    func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveRead request: CBATTRequest) {
        guard request.characteristic.uuid == NearbyInviteProtocol.infoCharacteristicUUID else {
            peripheral.respond(to: request, withResult: .requestNotSupported)
            return
        }
        guard request.offset <= infoData.count else {
            peripheral.respond(to: request, withResult: .invalidOffset)
            return
        }
        request.value = infoData.subdata(in: request.offset..<infoData.count)
        peripheral.respond(to: request, withResult: .success)
    }

    /// Reassembles a (possibly multi-part) write into a JoinRequest.
    func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveWrite requests: [CBATTRequest]) {
        guard let first = requests.first else { return }
        let parts = requests
            .filter { $0.characteristic.uuid == NearbyInviteProtocol.joinCharacteristicUUID }
            .sorted { $0.offset < $1.offset }
        let data = parts.reduce(into: Data()) { $0.append($1.value ?? Data()) }

        guard let request = try? JSONDecoder().decode(NearbyInviteProtocol.JoinRequest.self, from: data) else {
            peripheral.respond(to: first, withResult: .invalidAttributeValueLength)
            return
        }
        peripheral.respond(to: first, withResult: .success)

        let alreadyKnown = self.requests.contains { $0.id == request.id } || calendar.memberIds.contains(request.userId)
        if !alreadyKnown {
            self.requests.append(request)
        }
    }
}
