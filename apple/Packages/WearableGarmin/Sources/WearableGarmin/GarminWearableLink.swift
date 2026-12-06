import Foundation
import Observation
import ConnectIQ
import Domain

/// Montre Garmin reliée via Garmin Connect Mobile (SDK Connect IQ).
/// Appairage : `selectDevice()` ouvre Garmin Connect, l'utilisateur choisit sa montre, puis Garmin Connect
/// rouvre l'app par son schéma d'URL (`handleOpen(url:)`). La montre choisie est mémorisée.
@MainActor @Observable
public final class GarminWearableLink: WearableLink {
    public private(set) var isConnected = false
    public private(set) var deviceName: String?

    /// Texte affiché sur la ligne « Watch ».
    public var statusText: String {
        if isConnected { return deviceName.map { "Connectée · \($0)" } ?? "Connectée" }
        return deviceName.map { "\($0) · non connectée" } ?? "Connecter"
    }

    @ObservationIgnored private let urlScheme: String
    @ObservationIgnored private let appUUID: UUID
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var bridge: Bridge?
    @ObservationIgnored private var device: IQDevice?
    @ObservationIgnored private var app: IQApp?
    @ObservationIgnored fileprivate var actionHandler: (@MainActor (WatchAction) -> Void)?

    private static let deviceKey = "garmin.device"

    /// `urlScheme` : schéma d'URL de l'app (déclaré dans Info.plist). `appUUID` : identifiant de l'app de la montre (manifest.xml).
    public init(urlScheme: String, appUUID: UUID, defaults: UserDefaults = .standard) {
        self.urlScheme = urlScheme
        self.appUUID = appUUID
        self.defaults = defaults
        let bridge = Bridge()
        bridge.owner = self
        self.bridge = bridge
        ConnectIQ.sharedInstance().initialize(withUrlScheme: urlScheme, uiOverrideDelegate: nil)
        if let data = defaults.data(forKey: Self.deviceKey),
           let saved = try? NSKeyedUnarchiver.unarchivedObject(ofClass: IQDevice.self, from: data) {
            use(saved)
        }
    }

    // MARK: - WearableLink

    public func selectDevice() {
        ConnectIQ.sharedInstance().showDeviceSelection()
    }

    public func setActionHandler(_ handler: @escaping @MainActor (WatchAction) -> Void) {
        actionHandler = handler
    }

    public func send(_ state: WatchState) {
        guard isConnected, let app else { return }
        let payload = NSDictionary(dictionary: state.message as [String: Any])
        // « Transitoire » : un état périmé n'a pas d'intérêt, la montre n'a pas à les empiler.
        ConnectIQ.sharedInstance().sendMessage(payload, to: app, progress: { _, _ in }, completion: { _ in }, isTransient: true)
    }

    /// À appeler depuis `onOpenURL` : Garmin Connect rouvre l'app avec la montre choisie. Renvoie `true` si l'URL était la sienne.
    @discardableResult
    public func handleOpen(url: URL) -> Bool {
        guard url.scheme == urlScheme else { return false }
        let devices = ConnectIQ.sharedInstance().parseDeviceSelectionResponse(from: url) as? [IQDevice]
        if let first = devices?.first {
            if let data = try? NSKeyedArchiver.archivedData(withRootObject: first, requiringSecureCoding: true) {
                defaults.set(data, forKey: Self.deviceKey)
            }
            use(first)
        }
        return true
    }

    // MARK: - Interne

    private func use(_ newDevice: IQDevice) {
        device = newDevice
        deviceName = newDevice.friendlyName
        let newApp = IQApp(uuid: appUUID, store: appUUID, device: newDevice)
        app = newApp
        guard let bridge else { return }
        ConnectIQ.sharedInstance().register(forDeviceEvents: newDevice, delegate: bridge)
        ConnectIQ.sharedInstance().register(forAppMessages: newApp, delegate: bridge)
        // L'état « connectée » arrive par `deviceStatusChanged` juste après l'enregistrement.
        isConnected = false
    }

    fileprivate func connectionChanged(_ connected: Bool) {
        isConnected = connected
    }
}

/// Reçoit les rappels du SDK (sur un thread quelconque) et les renvoie sur le thread principal.
private final class Bridge: NSObject, IQDeviceEventDelegate, IQAppMessageDelegate, @unchecked Sendable {
    nonisolated(unsafe) weak var owner: GarminWearableLink?
    /// `IQDeviceStatus_Connected` dans le SDK Garmin.
    static let connectedStatus = 4

    func deviceStatusChanged(_ device: IQDevice!, status: IQDeviceStatus) {
        let connected = status.rawValue == Self.connectedStatus
        let owner = owner
        Task { @MainActor in owner?.connectionChanged(connected) }
    }

    func receivedMessage(_ message: Any!, from app: IQApp!) {
        guard let dictionary = message as? [String: Any], let action = WatchAction(message: dictionary) else { return }
        let owner = owner
        Task { @MainActor in owner?.actionHandler?(action) }
    }
}
