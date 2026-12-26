import SwiftUI
import Defaults
import KeyboardShortcuts

enum Constants {
	@MainActor
	static var websitesWindow: NSWindow? {
		NSApp.windows.first { $0.identifier?.rawValue == "websites" }
	}

	@MainActor
	static func openWebsitesWindow() {
		SSApp.forceActivate()
		EnvironmentValues().openWindow(id: "websites")
	}
}

extension Defaults.Keys {
	static let websites = Key<[Website]>("websites", default: [])
	static let isBrowsingMode = Key<Bool>("isBrowsingMode", default: false)

	// Settings
	static let hideMenuBarIcon = Key<Bool>("hideMenuBarIcon", default: false)
	static let opacity = Key<Double>("opacity", default: 1)
	static let reloadInterval = Key<Double?>("reloadInterval")
	static let display = Key<Display?>("display")
	static let wallpaperDisplayIDs = Key<[UUID]?>("wallpaperDisplayIDs")
	static let wallpaperWebsiteIDs = Key<[String: UUID]>("wallpaperWebsiteIDs", default: [:])
	static let motionLayout = Key<WallpaperLayout>("motionLayout", default: .automatic)
	static let motionDisplayIDs = Key<[UUID]?>("motionDisplayIDs")
	static let lastMotionID = Key<String?>("lastMotionID")
	static let motionID = Key<String?>("motionID")
	static let wallpaperLayout = Key<WallpaperLayout>("wallpaperLayout", default: .normal)
	static let deactivateOnBattery = Key<Bool>("deactivateOnBattery", default: false)
	static let showOnAllSpaces = Key<Bool>("showOnAllSpaces", default: false)
	static let bringBrowsingModeToFront = Key<Bool>("bringBrowsingModeToFront", default: false)
	static let openExternalLinksInBrowser = Key<Bool>("openExternalLinksInBrowser", default: false)
	static let muteAudio = Key<Bool>("muteAudio", default: true)
	static let allowPointerLock = Key<Bool>("allowPointerLock", default: false)

	static let keepAwake = Key<KeepAwake>("keepAwake", default: .off)
	static let settingsTab = Key<SettingsTab>("settingsTab", default: .wallpaper)

	// Screen saver settings, kept here so they can be edited in Webby and sent to the screen saver. See `ScreenSaverSync`.
	static let saverWebsite = Key<String>("saverWebsite", default: "")
	static let saverSpan = Key<Bool>("saverSpan", default: false)
	static let saverDisplayWebsites = Key<[String: String]>("saverDisplayWebsites", default: [:])
	static let saverSettingsRevision = Key<Double>("saverSettingsRevision", default: 0)

	static let extendWebbyBelowMenuBar = Key<Bool>("extendPlashBelowMenuBar", default: false)
}

/// How Webby holds off sleep while it runs. The Windows edition uses the same three choices.
enum KeepAwake: String, CaseIterable, Identifiable, Defaults.Serializable {
	case off
	case system
	case systemAndDisplay

	var id: Self { self }

	var title: String {
		switch self {
		case .off: "Off"
		case .system: "Keep the computer awake"
		case .systemAndDisplay: "Keep the computer and display awake"
		}
	}
}

enum SettingsTab: String, Defaults.Serializable {
	case wallpaper
	case screenSaver
	case general
	case shortcuts
}

extension KeyboardShortcuts.Name {
	static let toggleBrowsingMode = Self("toggleBrowsingMode")
	static let toggleEnabled = Self("toggleEnabled")
	static let reload = Self("reload")
	static let nextWebsite = Self("nextWebsite")
	static let previousWebsite = Self("previousWebsite")
	static let randomWebsite = Self("randomWebsite")
}

extension Notification.Name {
	static let showAddWebsiteDialog = Self("showAddWebsiteDialog")
	static let showEditWebsiteDialog = Self("showEditWebsiteDialog")
}
