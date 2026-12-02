import Foundation
import Domain

/// Capteur de fréquence cardiaque factice : les tests fixent `bpm` à la main.
@MainActor
public final class FakeHeartRateSource: HeartRateSource {
    public var state: HeartRateConnectionState = .idle
    public var devices: [HeartRateDevice] = []
    public var bpm: Int?
    public private(set) var scanCount = 0

    public init(bpm: Int? = nil) { self.bpm = bpm }

    public func startScanning() { scanCount += 1; state = .scanning }
    public func stopScanning() { if state == .scanning { state = .idle } }
    public func connect(_ device: HeartRateDevice) { state = .connected(device.name) }
    public func disconnect() { state = .idle; bpm = nil }
}
