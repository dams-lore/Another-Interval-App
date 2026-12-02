import Foundation

/// Machines Concept2 reliées à un moniteur PM5.
public enum ErgMachine: String, Sendable, Codable, Equatable {
    case row, ski, bike

    /// Type de machine annoncé par le moniteur (octet « Erg Machine Type » de la spécification).
    public init?(typeCode: UInt8) {
        switch typeCode {
        case 0...20, 32, 224: self = .row           // RowErg (modèles B à E, dynamique, multi-erg)
        case 128, 143, 225: self = .ski             // SkiErg
        case 192...194, 207, 226: self = .bike      // BikeErg
        default: return nil
        }
    }

    /// Machine désignée par le nom d'un mouvement (« Row - Sprint », « Ski », « BikeErg »…), sinon `nil`.
    public static func machine(forMovement name: String) -> ErgMachine? {
        let words = name.lowercased().split { !$0.isLetter }.map(String.init)
        if words.contains(where: { ["row", "rower", "rowerg", "rowing"].contains($0) }) { return .row }
        if words.contains(where: { ["ski", "skierg", "skiing"].contains($0) }) { return .ski }
        if words.contains(where: { ["bike", "bikeerg", "bikerg", "cycling"].contains($0) }) { return .bike }
        return nil
    }
}

/// Dernières données reçues d'un ergomètre Concept2 (moniteur PM5 : RowErg, SkiErg, BikeErg).
/// Chaque champ reste `nil` tant que le moniteur ne l'a pas envoyé.
public struct ErgReading: Sendable, Equatable {
    public var machine: ErgMachine?
    /// Temps écoulé sur le moniteur, en secondes.
    public var elapsed: TimeInterval?
    public var distanceMeters: Double?
    /// Calories totales depuis le début du workout du moniteur.
    public var calories: Int?
    /// Allure actuelle en secondes pour 500 m.
    public var paceSecondsPer500m: Double?
    /// Puissance du dernier coup (rameur, ski) ou tour de pédale (bike), en watts.
    public var powerWatts: Int?
    /// Rythme de dépense instantané, en calories par heure.
    public var caloriesPerHour: Int?
    public var strokeRate: Int?
    public var heartRate: Int?

    public init(
        machine: ErgMachine? = nil,
        elapsed: TimeInterval? = nil,
        distanceMeters: Double? = nil,
        calories: Int? = nil,
        paceSecondsPer500m: Double? = nil,
        powerWatts: Int? = nil,
        caloriesPerHour: Int? = nil,
        strokeRate: Int? = nil,
        heartRate: Int? = nil
    ) {
        self.machine = machine
        self.elapsed = elapsed
        self.distanceMeters = distanceMeters
        self.calories = calories
        self.paceSecondsPer500m = paceSecondsPer500m
        self.powerWatts = powerWatts
        self.caloriesPerHour = caloriesPerHour
        self.strokeRate = strokeRate
        self.heartRate = heartRate
    }
}

/// Source de données d'un ergomètre (Bluetooth).
@MainActor
public protocol ErgSource: BluetoothSource {
    var reading: ErgReading? { get }
    /// Vrai si le moniteur accepte la remise à zéro depuis l'app (service de contrôle CSAFE trouvé).
    var canReset: Bool { get }
    /// Remet le moniteur à zéro (compteurs de calories, de distance et de temps du PM5).
    func resetMachine()
}

/// Trames CSAFE envoyées au moniteur PM5 (spécification « Concept2 PM CSAFE Communication Definition »).
public enum CSAFE {
    /// `CSAFE_RESET_CMD` : remet le moniteur dans son état initial.
    public static let resetCommand: UInt8 = 0x81

    /// Trame : début 0xF1, commandes, somme de contrôle (XOR des octets), fin 0xF2.
    public static func frame(_ content: [UInt8]) -> Data {
        let checksum = content.reduce(UInt8(0)) { $0 ^ $1 }
        return Data([0xF1] + content + [checksum, 0xF2])
    }

    public static var resetFrame: Data { frame([resetCommand]) }
}

/// Données mesurées sur une étape (calories, distance, moyennes).
public struct StepMetrics: Sendable, Equatable {
    public var calories: Int?
    public var distanceMeters: Double?
    public var avgWatts: Int?
    public var avgPaceSecondsPer500m: Double?
    public var avgCaloriesPerHour: Int?

    public init(calories: Int? = nil, distanceMeters: Double? = nil, avgWatts: Int? = nil, avgPaceSecondsPer500m: Double? = nil, avgCaloriesPerHour: Int? = nil) {
        self.calories = calories
        self.distanceMeters = distanceMeters
        self.avgWatts = avgWatts
        self.avgPaceSecondsPer500m = avgPaceSecondsPer500m
        self.avgCaloriesPerHour = avgCaloriesPerHour
    }
}

/// Suit une étape sur le rameur : calories et distance depuis son début, puissance moyenne, moyennes de fin d'étape.
/// Pur et testable. Gère la remise à zéro des compteurs du moniteur (un nouveau workout recommence à 0).
public struct ErgStepTracker: Sendable, Equatable {
    private var startCalories: Int?
    private var startDistance: Double?
    private var startTime: TimeInterval = 0
    private var powerSum = 0
    private var powerCount = 0

    public init() {}

    /// Démarre le suivi d'une nouvelle étape à l'instant `time` (secondes, même repère que `metrics(at:)`).
    public mutating func begin(with reading: ErgReading?, at time: TimeInterval) {
        startCalories = reading?.calories
        startDistance = reading?.distanceMeters
        startTime = time
        powerSum = 0
        powerCount = 0
    }

    /// À appeler à chaque rafraîchissement : cumule la puissance pour en faire la moyenne.
    public mutating func observe(_ reading: ErgReading?) {
        guard let reading else { return }
        if let calories = reading.calories {
            if let start = startCalories { if calories < start { startCalories = calories } } else { startCalories = calories }
        }
        if let distance = reading.distanceMeters {
            if let start = startDistance { if distance < start { startDistance = distance } } else { startDistance = distance }
        }
        if let power = reading.powerWatts, power > 0 {
            powerSum += power
            powerCount += 1
        }
    }

    public func calories(for reading: ErgReading?) -> Int? {
        guard let total = reading?.calories, let start = startCalories else { return nil }
        return max(0, total - start)
    }

    public func distance(for reading: ErgReading?) -> Double? {
        guard let total = reading?.distanceMeters, let start = startDistance else { return nil }
        return max(0, total - start)
    }

    /// Bilan de l'étape à l'instant `time`. `nil` si le rameur n'a rien mesuré.
    public func metrics(for reading: ErgReading?, at time: TimeInterval) -> StepMetrics? {
        let calories = calories(for: reading)
        let distance = distance(for: reading)
        let duration = max(0, time - startTime)
        var result = StepMetrics(calories: calories, distanceMeters: distance)
        if powerCount > 0 { result.avgWatts = Int((Double(powerSum) / Double(powerCount)).rounded()) }
        if let distance, distance >= 10, duration > 0 {
            result.avgPaceSecondsPer500m = duration / (distance / 500)
        }
        if let calories, calories > 0, duration >= 5 {
            result.avgCaloriesPerHour = Int((Double(calories) / duration * 3600).rounded())
        }
        let hasData = result.calories != nil || result.distanceMeters != nil || result.avgWatts != nil
        return hasData ? result : nil
    }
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
        if bytes.count >= 17, let machine = ErgMachine(typeCode: bytes[16]) { updated.machine = machine }
        return updated
    }

    /// Données de coup supplémentaires (0x0036, 18 octets) : puissance (W) puis dépense (cal/h).
    public static func additionalStrokeData(_ data: Data, into reading: ErgReading) -> ErgReading? {
        let bytes = [UInt8](data)
        guard bytes.count >= 7 else { return nil }
        var updated = reading
        updated.powerWatts = Int(u16(bytes, 3))
        updated.caloriesPerHour = Int(u16(bytes, 5))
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
