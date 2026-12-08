import Foundation
import SwiftUI
import TaskCore

public enum AppearancePreference: String, CaseIterable, Identifiable, Sendable {
    case lightFirst = "light"
    case system = "system"
    case dark = "dark"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .lightFirst: return "Soft Alabaster (Light)"
        case .system: return "Match System"
        case .dark: return "Warm Ink (Dark)"
        }
    }

    public var colorScheme: ColorScheme? {
        switch self {
        case .lightFirst: return .light
        case .system: return nil
        case .dark: return .dark
        }
    }
}

public enum CivicConstants {
    public static let appGroupID = "group.com.aungmyokyaw.civictask"
    public static let cloudKitContainerID = "iCloud.com.aungmyokyaw.civictask"
    public static let spotlightIndexName = "CivicTaskSpotlightIndex"

    public static var sharedDefaults: UserDefaults {
        UserDefaults(suiteName: appGroupID) ?? .standard
    }
}

@MainActor
@Observable
public final class CivicSettings {
    public static let shared = CivicSettings()

    private let defaults: UserDefaults

    public var appearance: AppearancePreference {
        didSet { defaults.set(appearance.rawValue, forKey: Keys.appearance) }
    }

    public var publicGoodCategory: PublicGoodCategory {
        didSet { defaults.set(publicGoodCategory.rawValue, forKey: Keys.publicGoodCategory) }
    }

    public var publicGoodOrgName: String {
        didSet { defaults.set(publicGoodOrgName, forKey: Keys.publicGoodOrgName) }
    }

    public var publicGoodURL: String {
        didSet { defaults.set(publicGoodURL, forKey: Keys.publicGoodURL) }
    }

    public var showCalendarOverlay: Bool {
        didSet { defaults.set(showCalendarOverlay, forKey: Keys.showCalendarOverlay) }
    }

    public var remindersBridgeEnabled: Bool {
        didSet { defaults.set(remindersBridgeEnabled, forKey: Keys.remindersBridgeEnabled) }
    }

    public var remindersBridgeListName: String {
        didSet { defaults.set(remindersBridgeListName, forKey: Keys.remindersBridgeListName) }
    }

    public var defaultFocusMinutes: Int {
        didSet { defaults.set(defaultFocusMinutes, forKey: Keys.defaultFocusMinutes) }
    }

    public var pinnedWatchProjectID: String {
        didSet { defaults.set(pinnedWatchProjectID, forKey: Keys.pinnedWatchProjectID) }
    }

    public init(defaults: UserDefaults = CivicConstants.sharedDefaults) {
        self.defaults = defaults
        let rawAppearance = defaults.string(forKey: Keys.appearance) ?? AppearancePreference.lightFirst.rawValue
        self.appearance = AppearancePreference(rawValue: rawAppearance) ?? .lightFirst

        let rawCat = defaults.string(forKey: Keys.publicGoodCategory) ?? PublicGoodCategory.personal.rawValue
        self.publicGoodCategory = PublicGoodCategory(rawValue: rawCat) ?? .personal

        self.publicGoodOrgName = defaults.string(forKey: Keys.publicGoodOrgName) ?? ""
        self.publicGoodURL = defaults.string(forKey: Keys.publicGoodURL) ?? ""
        self.showCalendarOverlay = defaults.object(forKey: Keys.showCalendarOverlay) as? Bool ?? true
        self.remindersBridgeEnabled = defaults.object(forKey: Keys.remindersBridgeEnabled) as? Bool ?? false
        self.remindersBridgeListName = defaults.string(forKey: Keys.remindersBridgeListName) ?? "CivicTask"
        let savedMinutes = defaults.integer(forKey: Keys.defaultFocusMinutes)
        self.defaultFocusMinutes = savedMinutes > 0 ? savedMinutes : 25
        self.pinnedWatchProjectID = defaults.string(forKey: Keys.pinnedWatchProjectID) ?? ""
    }

    private enum Keys {
        static let appearance = "civictask.appearance"
        static let publicGoodCategory = "civictask.publicGoodCategory"
        static let publicGoodOrgName = "civictask.publicGoodOrgName"
        static let publicGoodURL = "civictask.publicGoodURL"
        static let showCalendarOverlay = "civictask.showCalendarOverlay"
        static let remindersBridgeEnabled = "civictask.remindersBridgeEnabled"
        static let remindersBridgeListName = "civictask.remindersBridgeListName"
        static let defaultFocusMinutes = "civictask.defaultFocusMinutes"
        static let pinnedWatchProjectID = "civictask.pinnedWatchProjectID"
    }
}
