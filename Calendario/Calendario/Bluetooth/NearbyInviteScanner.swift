//
//  NearbyInviteScanner.swift
//  Calendario
//
//  BLE central side of "Invite nearby": finds people sharing a calendar,
//  reads what they're offering, and sends a join request.
//

import CoreBluetooth
import Foundation

final class NearbyInviteScanner: NSObject, ObservableObject {
    enum Status: Equatable {
        case idle
        case scanning
        case unavailable(String)
    }

    struct Host: Identifiable, Equatable {
        enum State: Equatable {
            case connecting
            case ready
            case requesting
            case requested
            case failed(String)
        }

        let id: UUID
        var info: NearbyInviteProtocol.CalendarInfo?
        var rssi: Int
        var state: State

        /// Rough distance from signal strength, for the UI.
        var proximity: String {
            switch rssi {
            case -55...0: "Very close"
            case -70 ..< -55: "Nearby"
            default: "Farther away"
            }
        }
    }

    @Published private(set) var status: Status = .idle
    @Published private(set) var hosts: [Host] = []

    private var central: CBCentralManager?
    private var peripherals: [UUID: CBPeripheral] = [:]
    private var infoCharacteristics: [UUID: CBCharacteristic] = [:]
    private var joinCharacteristics: [UUID: CBCharacteristic] = [:]

    func start() {
        guard central == nil else { return }
        central = CBCentralManager(delegate: self, queue: .main)
    }

    func stop() {
        central?.stopScan()
        for peripheral in peripherals.values {
            central?.cancelPeripheralConnection(peripheral)
        }
        central?.delegate = nil
        central = nil
        peripherals.removeAll()
        infoCharacteristics.removeAll()
        joinCharacteristics.removeAll()
        hosts.removeAll()
        status = .idle
    }

    func requestJoin(hostId: UUID, as user: AppUser) {
        guard let peripheral = peripherals[hostId], let characteristic = joinCharacteristics[hostId] else {
            update(hostId) { $0.state = .failed("Lost connection. Move closer and try again.") }
            return
        }
        let request = NearbyInviteProtocol.JoinRequest(userId: user.id, name: user.name, email: user.email)
        guard let data = try? JSONEncoder().encode(request) else { return }
        update(hostId) { $0.state = .requesting }
        peripheral.writeValue(data, for: characteristic, type: .withResponse)
    }

    private func update(_ id: UUID, _ change: (inout Host) -> Void) {
        guard let index = hosts.firstIndex(where: { $0.id == id }) else { return }
        change(&hosts[index])
    }
}

extension NearbyInviteScanner: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state == .poweredOn {
            central.scanForPeripherals(withServices: [NearbyInviteProtocol.serviceUUID],
                                       options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
            status = .scanning
        } else if let message = NearbyInviteProtocol.message(for: central.state) {
            status = .unavailable(message)
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let id = peripheral.identifier
        if peripherals[id] == nil {
            peripherals[id] = peripheral        // keep a strong reference or the connection drops
            peripheral.delegate = self
            hosts.append(Host(id: id, info: nil, rssi: RSSI.intValue, state: .connecting))
            central.connect(peripheral)
        } else {
            update(id) { $0.rssi = RSSI.intValue }
        }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices([NearbyInviteProtocol.serviceUUID])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        update(peripheral.identifier) { $0.state = .failed("Couldn't connect.") }
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        joinCharacteristics[peripheral.identifier] = nil
        update(peripheral.identifier) { host in
            if host.state != .requested {
                host.state = .failed("Out of range.")
            }
        }
    }
}

extension NearbyInviteScanner: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let service = peripheral.services?.first(where: { $0.uuid == NearbyInviteProtocol.serviceUUID }) else {
            update(peripheral.identifier) { $0.state = .failed("Not a Calendario device.") }
            return
        }
        peripheral.discoverCharacteristics([NearbyInviteProtocol.infoCharacteristicUUID,
                                            NearbyInviteProtocol.joinCharacteristicUUID], for: service)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        for characteristic in service.characteristics ?? [] {
            switch characteristic.uuid {
            case NearbyInviteProtocol.infoCharacteristicUUID:
                infoCharacteristics[peripheral.identifier] = characteristic
                peripheral.readValue(for: characteristic)
            case NearbyInviteProtocol.joinCharacteristicUUID:
                joinCharacteristics[peripheral.identifier] = characteristic
            default:
                break
            }
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard characteristic.uuid == NearbyInviteProtocol.infoCharacteristicUUID else { return }
        guard error == nil, let data = characteristic.value,
              let info = try? JSONDecoder().decode(NearbyInviteProtocol.CalendarInfo.self, from: data) else {
            update(peripheral.identifier) { $0.state = .failed("Couldn't read the invite.") }
            return
        }
        update(peripheral.identifier) { host in
            host.info = info
            host.state = .ready
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        update(peripheral.identifier) { host in
            host.state = error == nil ? .requested : .failed("Request failed. Try again.")
        }
    }
}
