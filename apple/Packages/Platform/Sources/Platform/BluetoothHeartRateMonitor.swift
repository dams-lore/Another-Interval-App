import Foundation
import Observation
import Domain
@preconcurrency import CoreBluetooth

/// Fréquence cardiaque via le service Bluetooth standard « Heart Rate » (0x180D) :
/// capteurs de poitrine, bracelets, montres qui diffusent leur FC (ex. Garmin : « Diffuser la FC »).
/// Le Bluetooth ne marche pas dans le simulateur : test sur l'iPhone avec un vrai capteur.
@MainActor @Observable
public final class BluetoothHeartRateMonitor: NSObject, HeartRateSource {
    public private(set) var state: HeartRateConnectionState = .idle
    public private(set) var devices: [HeartRateDevice] = []
    public private(set) var bpm: Int?

    @ObservationIgnored private var central: CBCentralManager?
    @ObservationIgnored private var peripherals: [UUID: CBPeripheral] = [:]
    @ObservationIgnored private var active: CBPeripheral?
    @ObservationIgnored private var wantsScan = false
    @ObservationIgnored private var keepConnected = false

    private static let heartRateService = CBUUID(string: "180D")
    private static let heartRateMeasurement = CBUUID(string: "2A37")

    public override init() {
        super.init()
    }

    // MARK: - HeartRateSource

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

    public func connect(_ device: HeartRateDevice) {
        guard let peripheral = peripherals[device.id] else { return }
        stopScanning()
        keepConnected = true
        active = peripheral
        state = .connecting
        central?.connect(peripheral)
    }

    public func disconnect() {
        keepConnected = false
        if let active { central?.cancelPeripheralConnection(active) }
        active = nil
        bpm = nil
        state = .idle
    }

    // MARK: - Interne

    /// Le gestionnaire Bluetooth n'est créé qu'au premier usage : c'est lui qui déclenche la demande d'autorisation.
    private func ensureCentral() {
        if central == nil { central = CBCentralManager(delegate: self, queue: nil) }
    }

    private func beginScanIfReady() {
        guard wantsScan, let central, central.state == .poweredOn else { return }
        state = .scanning
        central.scanForPeripherals(withServices: [Self.heartRateService], options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
    }
}

extension BluetoothHeartRateMonitor: @preconcurrency CBCentralManagerDelegate, @preconcurrency CBPeripheralDelegate {
    public func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            beginScanIfReady()
        case .poweredOff:
            state = .bluetoothOff
            bpm = nil
        case .unauthorized:
            state = .unauthorized
        default:
            break
        }
    }

    public func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let name = peripheral.name ?? (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? "Capteur"
        peripherals[peripheral.identifier] = peripheral
        if !devices.contains(where: { $0.id == peripheral.identifier }) {
            devices.append(HeartRateDevice(id: peripheral.identifier, name: name))
        }
    }

    public func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.delegate = self
        state = .connected(peripheral.name ?? "Capteur")
        peripheral.discoverServices([Self.heartRateService])
    }

    public func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        state = .failed("Connexion impossible. Rapproche le capteur et réessaie.")
        bpm = nil
    }

    public func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        bpm = nil
        if keepConnected {
            // Signal perdu pendant une séance : on tente de se reconnecter tout seul.
            state = .connecting
            central.connect(peripheral)
        } else {
            state = .idle
        }
    }

    public func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        for service in peripheral.services ?? [] where service.uuid == Self.heartRateService {
            peripheral.discoverCharacteristics([Self.heartRateMeasurement], for: service)
        }
    }

    public func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        for characteristic in service.characteristics ?? [] where characteristic.uuid == Self.heartRateMeasurement {
            peripheral.setNotifyValue(true, for: characteristic)
        }
    }

    public func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard characteristic.uuid == Self.heartRateMeasurement, let data = characteristic.value else { return }
        bpm = HeartRateParser.bpm(from: data)
    }
}
