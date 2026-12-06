import CoreGraphics

struct WallpaperGeometry {
	let bounds: CGRect
	let localFrames: [CGRect]

	init(frames: [CGRect]) {
		let bounds = frames.reduce(CGRect.null) { $0.union($1) }
		self.bounds = bounds
		localFrames = frames.map {
			$0.offsetBy(dx: -bounds.minX, dy: -bounds.minY)
		}
	}
}

extension WallpaperGeometry {
	/**
	Whether Span should use one window per display, each showing its slice of a shared canvas.

	A single window over several displays has one backing scale, so text is blurry on a Retina display beside a 1× display. With “Displays have separate Spaces” turned on, macOS also shows a window on only one display.
	*/
	static func spansWithWindowPerDisplay(scales: [CGFloat], displaysHaveSeparateSpaces: Bool) -> Bool {
		scales.count > 1 && (displaysHaveSeparateSpaces || Set(scales).count > 1)
	}

	/// The shared canvas in the coordinates of a window placed at `windowFrame`.
	func canvas(in windowFrame: CGRect) -> CGRect {
		bounds.offsetBy(dx: -windowFrame.minX, dy: -windowFrame.minY)
	}
}
