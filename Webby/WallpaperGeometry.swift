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
