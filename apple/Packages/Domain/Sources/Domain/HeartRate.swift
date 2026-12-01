import Foundation

/// Une mesure de fréquence cardiaque. `t` = secondes écoulées depuis le départ du chrono (après le compte à rebours).
public struct HRSample: Sendable, Codable, Equatable {
    public var t: TimeInterval
    public var bpm: Int

    public init(t: TimeInterval, bpm: Int) {
        self.t = t
        self.bpm = bpm
    }
}

/// Un appareil Bluetooth trouvé pendant la recherche.
public struct BluetoothDevice: Sendable, Equatable, Identifiable {
    public let id: UUID
    public let name: String

    public init(id: UUID, name: String) {
        self.id = id
        self.name = name
    }
}

public enum BluetoothConnectionState: Sendable, Equatable {
    case idle
    case scanning
    case connecting
    case connected(String)
    case bluetoothOff
    case unauthorized
    case failed(String)
}

public typealias HeartRateDevice = BluetoothDevice
public typealias HeartRateConnectionState = BluetoothConnectionState

/// Source Bluetooth (capteur de fréquence cardiaque, rameur…). Implémentée dans Platform.
@MainActor
public protocol BluetoothSource: AnyObject {
    var state: BluetoothConnectionState { get }
    var devices: [BluetoothDevice] { get }
    func startScanning()
    func stopScanning()
    func connect(_ device: BluetoothDevice)
    func disconnect()
}

/// Source de fréquence cardiaque (capteur de poitrine, montre qui diffuse la FC…).
@MainActor
public protocol HeartRateSource: BluetoothSource {
    /// Dernière mesure reçue (`nil` : pas de capteur connecté ou pas de signal).
    var bpm: Int? { get }
}

/// Décodage de la mesure du service Bluetooth standard « Heart Rate » (caractéristique 0x2A37).
public enum HeartRateParser {
    /// Premier octet = drapeaux ; bit 0 à 0 : valeur sur 1 octet, à 1 : sur 2 octets (petit-boutiste). 0 = pas de contact : ignoré.
    public static func bpm(from data: Data) -> Int? {
        let bytes = [UInt8](data)
        guard let flags = bytes.first else { return nil }
        let value: Int
        if flags & 0x01 == 0 {
            guard bytes.count >= 2 else { return nil }
            value = Int(bytes[1])
        } else {
            guard bytes.count >= 3 else { return nil }
            value = Int(bytes[1]) | (Int(bytes[2]) << 8)
        }
        return (30...250).contains(value) ? value : nil
    }
}

/// Moyenne, minimum et maximum d'une série de mesures.
public struct HeartRateStats: Sendable, Equatable {
    public let average: Int
    public let minimum: Int
    public let maximum: Int

    public init?(samples: [HRSample]) {
        guard !samples.isEmpty else { return nil }
        let values = samples.map(\.bpm)
        average = Int((Double(values.reduce(0, +)) / Double(values.count)).rounded())
        minimum = values.min() ?? 0
        maximum = values.max() ?? 0
    }

    /// Statistiques d'un intervalle de temps (par exemple un set).
    public init?(samples: [HRSample], from start: TimeInterval, to end: TimeInterval) {
        self.init(samples: samples.filter { $0.t >= start && $0.t < end })
    }
}
