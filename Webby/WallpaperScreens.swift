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
		let available = NSScreen.screens
		let ids = Defaults[.motionID] == nil ? selectedDisplayIDs :
			(Defaults[.motionDisplayIDs] ?? available.compactMap(\.uuid))
		let selected = ids.compactMap { id in
			available.first { $0.uuid == id }
		}

		return selected.isEmpty ? Array(available.prefix(1)) : selected
	}

	static func frame(for screen: NSScreen) -> CGRect {
		Defaults[.extendWebbyBelowMenuBar] ? screen.frame : screen.frameWithoutStatusBar
	}
}
