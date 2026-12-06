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
		case .normal: "One display"
		case .repeated: "Each display"
		case .span: "Span across displays"
		case .fill: "Image: fill each display"
		case .tile: "Image: tile on each display"
		}
	}

	var description: String {
		switch self {
		case .normal: "Shows the main website on the first checked display only."
		case .repeated: "Shows a page on every checked display. Pick a website beside a display to give it its own; the others show the main website."
		case .span: "Stretches the main website across all checked displays as if they were one big screen. Websites by display are kept for later."
		case .fill: "For a direct image address: fills each checked display, cropping as needed."
		case .tile: "For a direct image address: repeats the image at its original size on each checked display."
		}
	}

	var allowsWebsitePerDisplay: Bool {
		self == .repeated || self == .fill || self == .tile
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
