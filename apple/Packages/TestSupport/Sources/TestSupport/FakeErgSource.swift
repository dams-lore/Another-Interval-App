import Foundation
import Domain

/// Rameur factice : les tests fixent `reading` à la main.
@MainActor
public final class FakeErgSource: ErgSource {
    public var state: BluetoothConnectionState = .idle
    public var devices: [BluetoothDevice] = []
    public var reading: ErgReading?
    public var canReset = true
    public private(set) var resetCount = 0

    public init(calories: Int? = nil) {
        reading = calories.map { ErgReading(calories: $0) }
        if calories != nil { state = .connected("PM5 test") }
    }

    public func startScanning() { state = .scanning }
    public func stopScanning() { if state == .scanning { state = .idle } }
    public func connect(_ device: BluetoothDevice) { state = .connected(device.name) }
    public func resetMachine() { resetCount += 1; reading = reading.map { _ in ErgReading(calories: 0) } }
    public func disconnect() { state = .idle; reading = nil }
}
