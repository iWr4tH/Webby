import Foundation
import CoreGraphics


@main
struct WallpaperGeometryTests {
	static func main() {
		let left = CGRect(x: -1920, y: 0, width: 1920, height: 1080)
		let center = CGRect(x: 0, y: 0, width: 1920, height: 1080)
		let right = CGRect(x: 1920, y: 0, width: 1920, height: 1080)
		let sameSize = WallpaperGeometry(frames: [left, center, right])
		precondition(sameSize.bounds.size == CGSize(width: 5760, height: 1080))
		precondition(sameSize.localFrames[1].origin == CGPoint(x: 1920, y: 0))

		let portrait = CGRect(x: 48, y: 180, width: 900, height: 1600)
		let staggered = WallpaperGeometry(frames: [left, portrait])
		precondition(staggered.bounds == CGRect(x: -1920, y: 0, width: 2868, height: 1780))
		precondition(staggered.localFrames[1] == CGRect(x: 1968, y: 180, width: 900, height: 1600))
		precondition(!staggered.localFrames.contains { $0.contains(CGPoint(x: 1930, y: 500)) })

		let scaled4K = CGRect(x: 1920, y: 0, width: 2560, height: 1440)
		let mixedScale = WallpaperGeometry(frames: [center, scaled4K])
		precondition(mixedScale.bounds.size == CGSize(width: 4480, height: 1440))
		precondition(mixedScale.localFrames[0].maxX == mixedScale.localFrames[1].minX)
		precondition(WallpaperGeometry(frames: [center]).bounds.size == center.size)

		precondition(WallpaperGeometry(frames: []).bounds.isNull)
		precondition(WallpaperGeometry(frames: [portrait]).localFrames == [CGRect(origin: .zero, size: portrait.size)])
		precondition(mixedScale.canvas(in: scaled4K) == CGRect(x: -1920, y: 0, width: 4480, height: 1440))
		precondition(mixedScale.canvas(in: center) == CGRect(x: 0, y: 0, width: 4480, height: 1440))
		precondition(staggered.canvas(in: portrait) == CGRect(x: -1968, y: -180, width: 2868, height: 1780))
		precondition(WallpaperGeometry.spansWithWindowPerDisplay(scales: [1, 2], displaysHaveSeparateSpaces: false))
		precondition(WallpaperGeometry.spansWithWindowPerDisplay(scales: [2, 2], displaysHaveSeparateSpaces: true))
		precondition(!WallpaperGeometry.spansWithWindowPerDisplay(scales: [2, 2], displaysHaveSeparateSpaces: false))
		precondition(!WallpaperGeometry.spansWithWindowPerDisplay(scales: [1], displaysHaveSeparateSpaces: true))
		print("Wallpaper geometry tests passed.")
	}
}
