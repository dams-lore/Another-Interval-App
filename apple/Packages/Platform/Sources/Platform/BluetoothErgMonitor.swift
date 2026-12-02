import Foundation
import Observation
import Domain
@preconcurrency import CoreBluetooth

/// Lecture directe d'un moniteur Concept2 PM5 (RowErg, SkiErg, BikeErg) en Bluetooth : calories, distance, allure…
/// Formats : spécification Concept2 (service Rowing 0x0030, base d'UUID CE06XXXX-43E5-11E4-916C-0800200C9A66).
/// ⚠️ À tester avec un vrai PM5 ; un PM5 n'accepte en général qu'une seule application connectée : fermer ErgData.
@MainActor @Observable
public final class BluetoothErgMonitor: NSObject, ErgSource {
    public private(set) var state: BluetoothConnectionState = .idle
    public private(set) var devices: [BluetoothDevice] = []
    public private(set) var reading: ErgReading?
    /// Vrai quand le service de contrôle du PM5 a été trouvé (remise à zéro possible).
    public private(set) var canReset = false

    @ObservationIgnored private var central: CBCentralManager?
    @ObservationIgnored private var peripherals: [UUID: CBPeripheral] = [:]
    @ObservationIgnored private var active: CBPeripheral?
    @ObservationIgnored private var wantsScan = false
    @ObservationIgnored private var keepConnected = false
    @ObservationIgnored private var controlCharacteristic: CBCharacteristic?

    private static let rowingService = CBUUID(string: "CE060030-43E5-11E4-916C-0800200C9A66")
    /// Service de contrôle CSAFE : le téléphone écrit ses commandes dans la caractéristique « Receive » (0x0021).
    private static let controlService = CBUUID(string: "CE060020-43E5-11E4-916C-0800200C9A66")
    private static let controlReceive = CBUUID(string: "CE060021-43E5-11E4-916C-0800200C9A66")
    private static let generalStatus = CBUUID(string: "CE060031-43E5-11E4-916C-0800200C9A66")
    private static let additionalStatus1 = CBUUID(string: "CE060032-43E5-11E4-916C-0800200C9A66")
    private static let additionalStatus2 = CBUUID(string: "CE060033-43E5-11E4-916C-0800200C9A66")
    private static let additionalStrokeData = CBUUID(string: "CE060036-43E5-11E4-916C-0800200C9A66")

    public override init() {
        super.init()
    }

    public func startScanning() {
        wantsScan = true
        devices = []
        ensureCentral()
        beginScanIfReady()
    }

    public func stopScanning() {
        wantsScan = false
        central?.stopScan()
        if state == .scanning { state = .idle }
    }

    public func connect(_ device: BluetoothDevice) {
        guard let peripheral = peripherals[device.id] else { return }
        stopScanning()
        keepConnected = true
        active = peripheral
        state = .connecting
        central?.connect(peripheral)
    }

    /// Envoie « reset » au moniteur (⚠️ à valider sur un vrai PM5).
    public func resetMachine() {
        guard let active, let controlCharacteristic else { return }
        active.writeValue(CSAFE.resetFrame, for: controlCharacteristic, type: .withResponse)
    }

    public func disconnect() {
        keepConnected = false
        controlCharacteristic = nil
        canReset = false
        if let active { central?.cancelPeripheralConnection(active) }
        active = nil
        reading = nil
        state = .idle
    }

    private func ensureCentral() {
        if central == nil { central = CBCentralManager(delegate: self, queue: nil) }
    }

    private func beginScanIfReady() {
        guard wantsScan, let central, central.state == .poweredOn else { return }
        state = .scanning
        // Pas de filtre de service : le PM5 ne l'annonce pas toujours ; on filtre sur le nom (« PM5 4xxxxxxxx Row »).
        central.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
    }

    private func merge(_ update: ErgReading?) {
        if let update { reading = update }
    }
}

extension BluetoothErgMonitor: @preconcurrency CBCentralManagerDelegate, @preconcurrency CBPeripheralDelegate {
    public func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn: beginScanIfReady()
        case .poweredOff: state = .bluetoothOff; reading = nil
        case .unauthorized: state = .unauthorized
        default: break
        }
    }

    public func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let name = peripheral.name ?? (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? ""
        guard name.uppercased().contains("PM5") else { return }
        peripherals[peripheral.identifier] = peripheral
        if !devices.contains(where: { $0.id == peripheral.identifier }) {
            devices.append(BluetoothDevice(id: peripheral.identifier, name: name))
        }
    }

    public func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.delegate = self
        state = .connected(peripheral.name ?? "PM5")
        peripheral.discoverServices([Self.rowingService, Self.controlService])
    }

    public func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        state = .failed("Connexion impossible. Ferme ErgData, rapproche-toi du moniteur et réessaie.")
        reading = nil
    }

    public func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        reading = nil
        controlCharacteristic = nil
        canReset = false
        if keepConnected {
            state = .connecting
            central.connect(peripheral)
        } else {
            state = .idle
        }
    }

    public func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        for service in peripheral.services ?? [] {
            if service.uuid == Self.rowingService {
                peripheral.discoverCharacteristics([Self.generalStatus, Self.additionalStatus1, Self.additionalStatus2, Self.additionalStrokeData], for: service)
            } else if service.uuid == Self.controlService {
                peripheral.discoverCharacteristics([Self.controlReceive], for: service)
            }
        }
    }

    public func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        for characteristic in service.characteristics ?? [] {
            if characteristic.uuid == Self.controlReceive {
                controlCharacteristic = characteristic
                canReset = true
            } else {
                peripheral.setNotifyValue(true, for: characteristic)
            }
        }
    }

    public func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let data = characteristic.value else { return }
        let current = reading ?? ErgReading()
        switch characteristic.uuid {
        case Self.generalStatus: merge(PM5Parser.generalStatus(data, into: current))
        case Self.additionalStatus1: merge(PM5Parser.additionalStatus1(data, into: current))
        case Self.additionalStatus2: merge(PM5Parser.additionalStatus2(data, into: current))
        case Self.additionalStrokeData: merge(PM5Parser.additionalStrokeData(data, into: current))
        default: break
        }
    }
}
