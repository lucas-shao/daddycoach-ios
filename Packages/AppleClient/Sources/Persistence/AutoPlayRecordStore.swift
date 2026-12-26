import Algorithms
import Foundation

public protocol AutoPlayRecordStore: Sendable {
    func load() -> AutoPlayDayState?
    func save(_ state: AutoPlayDayState)
}

public final class UserDefaultsAutoPlayStore: AutoPlayRecordStore, @unchecked Sendable {
    private let key = "dc.autoplay.day"
    private let muteKey = "dc.audio.muted"

    public init() {}

    public func load() -> AutoPlayDayState? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(AutoPlayDayState.self, from: data)
    }

    public func save(_ state: AutoPlayDayState) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }

    public func loadMuted() -> Bool {
        UserDefaults.standard.bool(forKey: muteKey)
    }

    public func saveMuted(_ muted: Bool) {
        UserDefaults.standard.set(muted, forKey: muteKey)
    }
}
