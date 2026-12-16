/// The on/off decision, kept free of side effects so it can be unit-tested.
public struct Mode: Equatable, Sendable {
    public static let remotePlayBundleID = "com.playstation.RemotePlay"

    public private(set) var isOn = false
    /// Follow Remote Play: on when it opens, off when it quits.
    public var autoEnabled: Bool

    public init(autoEnabled: Bool = true) { self.autoEnabled = autoEnabled }

    public enum Event: Sendable {
        case appStarted(remotePlayRunning: Bool)
        case userToggled
        case remotePlayLaunched
        case remotePlayQuit
        case quitting
    }

    public enum Effect: Equatable, Sendable { case turnOn, turnOff, none }

    public mutating func handle(_ event: Event) -> Effect {
        let wanted: Bool
        switch event {
        case .appStarted(let running): wanted = autoEnabled && running
        case .userToggled: wanted = !isOn
        case .remotePlayLaunched: wanted = autoEnabled ? true : isOn
        case .remotePlayQuit: wanted = autoEnabled ? false : isOn
        case .quitting: wanted = false
        }
        let changed = wanted != isOn
        isOn = wanted
        // On start and quit, always sync the system (heals a leftover state after a crash).
        switch event {
        case .appStarted, .quitting: return wanted ? .turnOn : .turnOff
        default: return changed ? (wanted ? .turnOn : .turnOff) : .none
        }
    }
}
