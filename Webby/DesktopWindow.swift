import Cocoa

final class DesktopWindow: NSWindow {
	override var canBecomeMain: Bool { isInteractive }
	override var canBecomeKey: Bool { isInteractive }
	override var acceptsFirstResponder: Bool { isInteractive }

	private let wallpaperView = NSView()
	private var motion: MotionView?

	func showMovie(_ sources: [URL], sharing group: inout MotionPlaybackGroup) -> MotionPlayback {
		let view = motion ?? MotionView(frame: wallpaperView.bounds)
		if motion == nil {
			motion = view
			wallpaperView.subviews = [view]
			layOutWebView()
		}
		let playback = group.playback(for: sources, reusing: view.playback)
		view.play(sources: sources, sharing: playback)
		return playback
	}

	func stopMovie() {
		motion?.stop()
		motion?.removeFromSuperview()
		motion = nil
	}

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

	/// The web page's frame in window coordinates when this window shows one slice of a larger Span canvas.
	private var canvas: CGRect?

	func setWebView(_ webView: NSView) {
		stopMovie()
		if wallpaperView.subviews.first === webView { return }
		wallpaperView.subviews = [webView]
		layOutWebView()
	}

	private func layOutWebView() {
		guard let webView = wallpaperView.subviews.first else {
			return
		}

		if let canvas {
			webView.autoresizingMask = []
			webView.frame = canvas
		} else {
			webView.autoresizingMask = [.width, .height]
			webView.frame = wallpaperView.bounds
		}
	}

	/**
	Place the window.

	- Parameter windowFrame: Show only this part of the geometry, such as one display of a Span. The web page keeps the size of the whole geometry and is offset so each display shows its own slice.
	*/
	func apply(_ geometry: WallpaperGeometry, showing windowFrame: CGRect? = nil) {
		guard !geometry.bounds.isNull else {
			orderOut(nil)
			return
		}

		let target = windowFrame ?? geometry.bounds
		if frame != target {
			setFrame(target, display: true)
		}

		canvas = windowFrame.map { geometry.canvas(in: $0) }
		layOutWebView()

		guard windowFrame == nil else {
			wallpaperView.layer?.mask = nil
			return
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
