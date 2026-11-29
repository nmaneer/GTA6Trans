import Foundation

/// Settings shared between the app and the broadcast extension through the App Group.
enum Settings {
    static let groupID: String = Bundle.main.object(forInfoDictionaryKey: "AppGroupID") as? String ?? ""
    static let store: UserDefaults = UserDefaults(suiteName: groupID) ?? .standard

    private static func string(_ key: String, _ fallback: String = "") -> String {
        store.string(forKey: key) ?? fallback
    }

    static var apiKey: String {
        get { string("apiKey") }
        set { store.set(newValue.trimmingCharacters(in: .whitespacesAndNewlines), forKey: "apiKey") }
    }
    static var model: String {
        get { string("model", "claude-opus-5-5") }
        set { store.set(newValue, forKey: "model") }
    }
    static var tvHost: String {
        get { string("tvHost") }
        set { store.set(newValue.trimmingCharacters(in: .whitespacesAndNewlines), forKey: "tvHost") }
    }
    static var tvKey: String? {
        get { store.string(forKey: "tvKey") }
        set { store.set(newValue, forKey: "tvKey") }
    }
    /// Subtitle area as fractions of the landscape game picture.
    static var regionTop: Double {
        get { store.object(forKey: "regionTop") as? Double ?? 0.78 }
        set { store.set(newValue, forKey: "regionTop") }
    }
    static var regionHeight: Double {
        get { store.object(forKey: "regionHeight") as? Double ?? 0.18 }
        set { store.set(newValue, forKey: "regionHeight") }
    }
    static var showEnglish: Bool {
        get { store.bool(forKey: "showEnglish") }
        set { store.set(newValue, forKey: "showEnglish") }
    }

    // Status written by the extension, shown in the app.
    static func report(english: String? = nil, thai: String? = nil, status: String? = nil) {
        if let english { store.set(english, forKey: "lastEnglish") }
        if let thai { store.set(thai, forKey: "lastThai") }
        if let status { store.set(status, forKey: "status") }
        store.set(Date().timeIntervalSince1970, forKey: "statusAt")
    }
    static var lastEnglish: String { string("lastEnglish") }
    static var lastThai: String { string("lastThai") }
    static var status: String { string("status") }
    static var statusAt: Date? {
        let t = store.double(forKey: "statusAt")
        return t > 0 ? Date(timeIntervalSince1970: t) : nil
    }
}
