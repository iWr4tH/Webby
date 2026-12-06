import Cocoa
import Defaults

enum WallpaperLayout: String, CaseIterable, Defaults.Serializable, Identifiable {
	case normal
	case repeated
	case span
	case fill
	case tile

	var id: Self { self }

	var title: String {
		switch self {
		case .normal: "Normal"
		case .repeated: "Repeat"
		case .span: "Span"
		case .fill: "Fill"
		case .tile: "Tile"
		}
	}

	var description: String {
		switch self {
		case .normal: "Show the website on the first selected display."
		case .repeated: "Show a page on each selected display. Use Websites by display to pick separate sites."
		case .span: "Show the active website across the selected displays. Separate websites are kept for other layouts."
		case .fill: "Fill each display with a standalone image, cropping as needed."
		case .tile: "Repeat a standalone image at its original size on each display."
		}
	}

	static var initialDisplayIDs: [UUID] {
		[Defaults[.display]?.id ?? Display.main?.id].compactMap { $0 }
	}

	static var selectedDisplayIDs: [UUID] {
		Defaults[.wallpaperDisplayIDs] ?? initialDisplayIDs
	}

	static var selectedScreens: [NSScreen] {
		let available = NSScreen.screens
		let selected = selectedDisplayIDs.compactMap { id in
			available.first { $0.uuid == id }
		}

		return selected.isEmpty ? Array(available.prefix(1)) : selected
	}

	static func frame(for screen: NSScreen) -> CGRect {
		Defaults[.extendWebbyBelowMenuBar] ? screen.frame : screen.frameWithoutStatusBar
	}
}
