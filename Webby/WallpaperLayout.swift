import Foundation
import CoreGraphics

enum WallpaperLayout: String, CaseIterable, Identifiable {
	case automatic
	case normal
	case repeated
	case span
	case fill
	case tile

	var id: Self { self }

	var title: String {
		switch self {
		case .automatic: "Automatic"
		case .normal: "One display"
		case .repeated: "Each display"
		case .span: "Span across displays"
		case .fill: "Image: fill each display"
		case .tile: "Image: tile on each display"
		}
	}

	var description: String {
		switch self {
		case .automatic: motionDescription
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

	/// Resolve only after selecting connected displays. Frame coordinates use one
	/// desktop space. Multiplying individual origins by their scale breaks seams.
	func resolved(frames: [CGRect], importedAspect: CGFloat? = nil) -> Self {
		guard self == .automatic else { return effective(moving: true) }
		guard frames.count > 1 else { return .normal }
		let row = frames.sorted { $0.minX < $1.minX }
		guard row.allSatisfy({ $0.width > $0.height && $0.height > 0 }),
			zip(row, row.dropFirst()).allSatisfy({ abs($0.maxX - $1.minX) <= 2 })
		else { return .repeated }

		let bounds = row.reduce(CGRect.null) { $0.union($1) }
		let overlap = row.map(\.maxY).min()! - row.map(\.minY).max()!
		let ratio = bounds.width / bounds.height
		guard overlap >= bounds.height * 0.55 else { return .repeated }
		if let aspect = importedAspect {
			// Keep at least 75% of an imported composition in automatic mode.
			return min(aspect / ratio, ratio / aspect) >= 0.75 ? .span : .repeated
		}
		return (2.2...6.25).contains(ratio) ? .span : .repeated
	}

	var motionDescription: String {
		switch self {
		case .automatic: "Span a row of landscape displays. Other arrangements show a scene on each display."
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

/// Match the shape first, then the smallest suitable resolution in that family.
enum MotionFormat: String, CaseIterable {
	case hd = ""
	case qhd = "QHD"
	case uhd = "UHD"
	case compact = "Compact"
	case panorama = "Panorama"
	case wide = "Wide"

	static func best(for canvas: CGSize, scale: CGFloat = 1) -> Self {
		guard canvas.width > 0, canvas.height > 0 else { return .hd }
		let width = canvas.width * scale
		let height = canvas.height * scale
		if canvas.width / canvas.height >= 2.2 {
			if width <= 3840 && height <= 900 { return .compact }
			return width <= 6400 && height <= 1500 ? .panorama : .wide
		}
		if width <= 1920 && height <= 1080 { return .hd }
		return width <= 2560 && height <= 1440 ? .qhd : .uhd
	}

	var fallback: Self? {
		switch self {
		case .panorama, .wide: .compact
		case .qhd, .uhd: .hd
		default: nil
		}
	}
}

/// Desktop coordinates stay in points, including on mixed-scale desktops.
struct MotionDisplay: Equatable {
	let frame: CGRect
	var scale: CGFloat = 1

	var resolution: String {
		"\(Int(frame.width * scale)) × \(Int(frame.height * scale))"
	}
}

struct MotionPreviewPlan: Equatable {
	let displays: [MotionDisplay]
	let layout: WallpaperLayout
	let bounds: CGRect
	let summary: String

	init(_ selected: [MotionDisplay], requested: WallpaperLayout, aspect: CGFloat?, oneDisplay: Bool) {
		let available = selected.filter { !$0.frame.isEmpty }
		let resolved = requested.resolved(frames: available.map(\.frame), importedAspect: aspect)
		layout = oneDisplay ? .normal : resolved
		displays = layout == .normal ? Array(available.prefix(1)) : available
		bounds = displays.reduce(CGRect.null) { $0.union($1.frame) }

		let prefix = requested == .automatic ? "Automatic · " : ""
		if available.isEmpty {
			summary = "Waiting for a display"
		} else if resolved == .normal || available.count == 1 {
			summary = prefix + "One display"
		} else {
			summary = prefix + (resolved == .span ? "Spanning \(available.count) displays" : "Repeating on \(available.count) displays")
		}
	}

	/// A span is one clipped video. Repeat fills each rectangle independently.
	var canvases: [CGRect] {
		layout == .span && !displays.isEmpty ? [bounds] : displays.map(\.frame)
	}

	func local(_ frame: CGRect, scale: CGFloat) -> CGRect {
		CGRect(x: (frame.minX - bounds.minX) * scale, y: (frame.minY - bounds.minY) * scale,
			width: frame.width * scale, height: frame.height * scale)
	}
}
