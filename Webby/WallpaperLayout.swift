import Foundation

enum WallpaperLayout: String, CaseIterable, Identifiable {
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

	func effective(moving: Bool) -> Self {
		moving && (self == .fill || self == .tile) ? .repeated : self
	}

	var motionDescription: String {
		switch self {
		case .normal: "Fill the first checked display with a silent video loop."
		case .span: "Fill the combined area of all checked displays with one scene."
		default: "Fill each checked display with the same scene."
		}
	}

	var allowsWebsitePerDisplay: Bool {
		self == .repeated || self == .fill || self == .tile
	}

	func assignedWebsiteID(for display: UUID?, assignments: [String: UUID]) -> UUID? {
		guard allowsWebsitePerDisplay, let display else { return nil }
		return assignments[display.uuidString]
	}
}
