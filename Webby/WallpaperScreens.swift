import Cocoa
import Defaults

extension WallpaperLayout: Defaults.Serializable {
	static var initialDisplayIDs: [UUID] {
		[Defaults[.display]?.id ?? Display.main?.id].compactMap { $0 }
	}

	static var selectedDisplayIDs: [UUID] {
		Defaults[.wallpaperDisplayIDs] ?? initialDisplayIDs
	}

	static var selectedScreens: [NSScreen] {
		Defaults[.motionID] == nil ? screens(for: selectedDisplayIDs) : motionScreens
	}

	static var motionScreens: [NSScreen] {
		screens(for: Defaults[.motionDisplayIDs] ?? NSScreen.screens.compactMap(\.uuid))
	}

	private static func screens(for ids: [UUID]) -> [NSScreen] {
		let available = NSScreen.screens
		let selected = ids.compactMap { id in
			available.first { $0.uuid == id }
		}

		return selected.isEmpty ? Array(available.prefix(1)) : selected
	}

	static func frame(for screen: NSScreen) -> CGRect {
		Defaults[.extendWebbyBelowMenuBar] ? screen.frame : screen.frameWithoutStatusBar
	}
}
