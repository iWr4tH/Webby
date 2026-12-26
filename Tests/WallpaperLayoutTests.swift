import Foundation
import CoreGraphics

@main
struct WallpaperLayoutTests {
	static func main() {
		let display = UUID()
		let site = UUID()
		let assignments = [display.uuidString: site]
		for layout in [WallpaperLayout.repeated, .normal, .span, .fill, .tile, .repeated] {
			precondition(layout.effective(moving: false) == layout)
			precondition(layout.effective(moving: true) == ([.fill, .tile].contains(layout) ? .repeated : layout))
			let expected = [.normal, .span].contains(layout) ? nil : site
			precondition(layout.assignedWebsiteID(for: display, assignments: assignments) == expected)
			precondition(layout.assignedWebsiteID(for: nil, assignments: assignments) == nil)
			precondition(layout.assignedWebsiteID(for: UUID(), assignments: assignments) == nil)
		}
		print("Wallpaper website selection tests passed.")

		let hd = CGRect(x: 0, y: 0, width: 1920, height: 1080)
		let left = hd.offsetBy(dx: -1920, dy: 0)
		let right = hd.offsetBy(dx: 1920, dy: 0)
		let row = [right, left, hd]
		precondition(WallpaperLayout.automatic.resolved(frames: [hd]) == .normal)
		precondition(WallpaperLayout.automatic.resolved(frames: row) == .span)
		precondition(WallpaperLayout.automatic.resolved(frames: [left, hd]) == .span)
		precondition(WallpaperLayout.automatic.resolved(frames: [left, right]) == .repeated)
		precondition(WallpaperLayout.automatic.resolved(frames: [hd, right.offsetBy(dx: 0, dy: 100)]) == .span)
		precondition(WallpaperLayout.automatic.resolved(frames: [hd, hd.offsetBy(dx: 0, dy: 1080)]) == .repeated)
		precondition(WallpaperLayout.automatic.resolved(frames: [hd, CGRect(x: 1920, y: 0, width: 1080, height: 1920)]) == .repeated)
		precondition(WallpaperLayout.automatic.resolved(frames: row, importedAspect: 16.0 / 9) == .repeated)
		precondition(WallpaperLayout.automatic.resolved(frames: row, importedAspect: 5.3) == .span)
		precondition(WallpaperLayout.span.resolved(frames: row, importedAspect: 16.0 / 9) == .span)
		precondition(WallpaperLayout.normal.resolved(frames: row) == .normal)
		precondition(MotionFormat.best(for: hd.size) == .hd)
		precondition(MotionFormat.best(for: hd.size, scale: 2) == .uhd)
		precondition(MotionFormat.best(for: CGSize(width: 3840, height: 900)) == .compact)
		precondition(MotionFormat.best(for: CGSize(width: 2560, height: 1440)) == .qhd)
		precondition(MotionFormat.best(for: CGSize(width: 2561, height: 1440)) == .uhd)
		precondition(MotionFormat.best(for: CGSize(width: 2560, height: 1441)) == .uhd)
		precondition(MotionFormat.best(for: CGSize(width: 3200, height: 720), scale: 2) == .panorama)
		for size in [CGSize(width: 6400, height: 1440), CGSize(width: 5760, height: 1080),
			CGSize(width: 6400, height: 1500), CGSize(width: 3840, height: 1080)] {
			precondition(MotionFormat.best(for: size) == .panorama)
		}
		for size in [CGSize(width: 6000, height: 1800), CGSize(width: 6401, height: 1440),
			CGSize(width: 7680, height: 1440), CGSize(width: 6400, height: 1501)] {
			precondition(MotionFormat.best(for: size) == .wide)
		}
		print("Automatic display layout and resolution selection passed.")

		let center = CGRect(x: 0, y: 0, width: 2560, height: 1440)
		let staggered = [MotionDisplay(frame: left), MotionDisplay(frame: center, scale: 2),
			MotionDisplay(frame: hd.offsetBy(dx: 2560, dy: 0))]
		let preview = MotionPreviewPlan(staggered, requested: .automatic, aspect: nil, oneDisplay: false)
		precondition(preview.summary == "Automatic · Spanning 3 displays")
		precondition(preview.canvases == [CGRect(x: -1920, y: 0, width: 6400, height: 1440)])
		precondition(preview.local(left, scale: 0.1) == CGRect(x: 0, y: 0, width: 192, height: 108))
		precondition(preview.local(center, scale: 0.1) == CGRect(x: 192, y: 0, width: 256, height: 144))
		precondition(preview.local(staggered[2].frame, scale: 0.1) == CGRect(x: 448, y: 0, width: 192, height: 108))
		precondition(staggered[1].resolution == "5120 × 2880")
		let comparison = MotionPreviewPlan(staggered, requested: .automatic, aspect: nil, oneDisplay: true)
		precondition(comparison.canvases == [left] && comparison.summary == preview.summary)
		let gap = MotionPreviewPlan([MotionDisplay(frame: left), MotionDisplay(frame: right)],
			requested: .automatic, aspect: nil, oneDisplay: false)
		precondition(gap.canvases == [left, right] && gap.local(right, scale: 1).minX == 3840)
		let imported = MotionPreviewPlan(staggered, requested: .automatic, aspect: 16.0 / 9, oneDisplay: false)
		precondition(imported.canvases == staggered.map(\.frame))
		precondition(MotionPreviewPlan(staggered, requested: .normal, aspect: nil, oneDisplay: false).canvases == [left])
		precondition(MotionPreviewPlan([], requested: .automatic, aspect: nil, oneDisplay: false).canvases.isEmpty)
		print("Gallery comparison, gaps, mixed scales and display proportions passed.")
	}
}
