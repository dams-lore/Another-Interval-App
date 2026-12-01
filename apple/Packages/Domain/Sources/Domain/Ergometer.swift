import Foundation

/// Dernières données reçues d'un ergomètre Concept2 (moniteur PM5 : RowErg, SkiErg, BikeErg).
/// Chaque champ reste `nil` tant que le moniteur ne l'a pas envoyé.
public struct ErgReading: Sendable, Equatable {
    /// Temps écoulé sur le moniteur, en secondes.
    public var elapsed: TimeInterval?
    public var distanceMeters: Double?
    /// Calories totales depuis le début du workout du moniteur.
    public var calories: Int?
    /// Allure actuelle en secondes pour 500 m.
    public var paceSecondsPer500m: Double?
    public var strokeRate: Int?
    public var heartRate: Int?

    public init(
        elapsed: TimeInterval? = nil,
        distanceMeters: Double? = nil,
        calories: Int? = nil,
        paceSecondsPer500m: Double? = nil,
        strokeRate: Int? = nil,
        heartRate: Int? = nil
    ) {
        self.elapsed = elapsed
        self.distanceMeters = distanceMeters
        self.calories = calories
        self.paceSecondsPer500m = paceSecondsPer500m
        self.strokeRate = strokeRate
        self.heartRate = heartRate
    }
}

/// Source de données d'un ergomètre (Bluetooth).
@MainActor
public protocol ErgSource: BluetoothSource {
    var reading: ErgReading? { get }
}

/// Décodage des messages Bluetooth du moniteur PM5 (spécification « Concept2 PM CSAFE Communication Definition »,
/// révision 0.31, service Rowing 0x0030). Octets en petit-boutiste.
public enum PM5Parser {
    /// État général (0x0031, 19 octets) : temps écoulé (0,01 s) puis distance (0,1 m), sur 3 octets chacun.
    public static func generalStatus(_ data: Data, into reading: ErgReading) -> ErgReading? {
        let bytes = [UInt8](data)
        guard bytes.count >= 6 else { return nil }
        var updated = reading
        updated.elapsed = Double(u24(bytes, 0)) * 0.01
        updated.distanceMeters = Double(u24(bytes, 3)) * 0.1
        return updated
    }

    /// État additionnel 1 (0x0032, 17 octets) : cadence, FC (255 = invalide), allure actuelle (0,01 s par 500 m).
    public static func additionalStatus1(_ data: Data, into reading: ErgReading) -> ErgReading? {
        let bytes = [UInt8](data)
        guard bytes.count >= 9 else { return nil }
        var updated = reading
        updated.elapsed = Double(u24(bytes, 0)) * 0.01
        updated.strokeRate = Int(bytes[5])
        updated.heartRate = bytes[6] == 255 || bytes[6] == 0 ? nil : Int(bytes[6])
        let pace = Int(u16(bytes, 7))
        updated.paceSecondsPer500m = pace > 0 ? Double(pace) * 0.01 : nil
        return updated
    }

    /// État additionnel 2 (0x0033, 20 octets) : calories totales (octets 6 et 7).
    public static func additionalStatus2(_ data: Data, into reading: ErgReading) -> ErgReading? {
        let bytes = [UInt8](data)
        guard bytes.count >= 8 else { return nil }
        var updated = reading
        updated.elapsed = Double(u24(bytes, 0)) * 0.01
        updated.calories = Int(u16(bytes, 6))
        return updated
    }

    private static func u16(_ bytes: [UInt8], _ index: Int) -> UInt16 {
        UInt16(bytes[index]) | (UInt16(bytes[index + 1]) << 8)
    }

    private static func u24(_ bytes: [UInt8], _ index: Int) -> UInt32 {
        UInt32(bytes[index]) | (UInt32(bytes[index + 1]) << 8) | (UInt32(bytes[index + 2]) << 16)
    }
}
