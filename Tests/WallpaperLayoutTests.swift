import Foundation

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
	}
}
