import Cocoa

final class DesktopWindow: NSWindow {
	override var canBecomeMain: Bool { isInteractive }
	override var canBecomeKey: Bool { isInteractive }
	override var acceptsFirstResponder: Bool { isInteractive }

	private let wallpaperView = NSView()
	private let displayMask = CAShapeLayer()

	var isInteractive = false {
		didSet {
			if isInteractive {
				level = Defaults[.bringBrowsingModeToFront] ? .floating : (.desktopIcon + 1) // The `+ 1` fixes a weird issue where the window is sometimes not interactive. (macOS 11.2.1)
				orderFront(self)
				ignoresMouseEvents = false
			} else {
				level = .desktop
				orderBack(self)

				// Even though the window is on `.desktop` level, the user would be able to interact if they hide desktop icons.
				ignoresMouseEvents = true
			}
		}
	}

	convenience init() {
		self.init(
			contentRect: .zero,
			styleMask: [
				.borderless
			],
			backing: .buffered,
			defer: false
		)

		self.isOpaque = false
		self.ignoresMouseEvents = true
		self.backgroundColor = .clear
		self.level = .desktop
		self.isRestorable = false
		self.canHide = false
		self.displaysWhenScreenProfileChanges = true
		self.collectionBehavior = [
			.stationary,
			.ignoresCycle,
			.fullScreenNone // This ensures that if Webby is launched while an app is fullscreen (fullscreen is a separate space), it will not show behind that app and instead show in the primary space.
		]

		isReleasedWhenClosed = false
		wallpaperView.wantsLayer = true
		contentView = wallpaperView
		disableSnapshotRestoration()
	}

	override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
		frameRect
	}

	func setWebView(_ webView: NSView) {
		wallpaperView.subviews = [webView]
		webView.frame = wallpaperView.bounds
		webView.autoresizingMask = [.width, .height]
	}

	func apply(_ geometry: WallpaperGeometry) {
		guard !geometry.bounds.isNull else {
			orderOut(nil)
			return
		}

		if frame != geometry.bounds {
			setFrame(geometry.bounds, display: true)
		}

		guard geometry.localFrames.count > 1 else {
			wallpaperView.layer?.mask = nil
			return
		}

		let visibleArea = CGMutablePath()
		for frame in geometry.localFrames {
			visibleArea.addRect(frame)
		}

		CATransaction.begin()
		CATransaction.setDisableActions(true)
		displayMask.frame = wallpaperView.bounds
		displayMask.path = visibleArea
		wallpaperView.layer?.mask = displayMask
		CATransaction.commit()
	}
}
