import SwiftUI
import IOKit.pwr_mgt

@MainActor
final class AppState: ObservableObject {
	static let shared = AppState()

	var cancellables = Set<AnyCancellable>()

	let menu = SSMenu()
	let powerSourceWatcher = PowerSourceWatcher()

	private(set) lazy var statusItem = with(NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)) {
		$0.isVisible = true
		$0.behavior = [.removalAllowed, .terminationOnRemoval]
		$0.menu = menu
		$0.button!.image = NSImage(named: "WebbyStatus")
		$0.button!.setAccessibilityTitle(SSApp.name)
	}

	private(set) lazy var statusItemButton = statusItem.button!

	private(set) lazy var webViewController = WebViewController()

	private(set) lazy var desktopWindow = with(DesktopWindow()) {
		$0.setWebView(webViewController.webView)
	}

	@MainActor
	private struct WallpaperSurface {
		let window: DesktopWindow
		let controller: WebViewController

		init() {
			window = DesktopWindow()
			controller = WebViewController()
			controller.isSecondary = true
			window.setWebView(controller.webView)
		}
	}

	@Published private(set) var activePages = [UUID: WebViewController]()
	private(set) var sharedSpan = false
	private var primaryDisplayID: UUID?
	private var recreateOnEnable = false
	private var secondarySurfaces = [UUID: WallpaperSurface]()
	/// Span shows each display's slice of one canvas in its own window. See `WallpaperGeometry.spansWithWindowPerDisplay`.
	private var isSpanSplitAcrossWindows = false
	/// The size of the whole Span canvas, used for `[[screenWidth]]` and `[[screenHeight]]`.
	private var spanViewport: CGSize?
	private var keepAwakeAssertion = IOPMAssertionID(0)
	private var wallpaperWindows: [DesktopWindow] {
		[desktopWindow] + secondarySurfaces.values.map(\.window)
	}

	var showingMovie: Bool { Defaults[.motionID] != nil }
	@Published private(set) var motionError: String?
	@Published private(set) var motionSummary = ""
	private var spanFormat: MotionFormat?
	private var individualFormats = [UUID: MotionFormat]()

	var isBrowsingMode = false {
		didSet {
			updateWindowAppearance()
			resetTimer()
		}
	}

	var isEnabled = true {
		didSet {
			guard oldValue != isEnabled else {
				return
			}

			resetTimer()
			statusItemButton.appearsDisabled = !isEnabled

			if isEnabled {
				refreshWallpaperLayout()
			} else {
				activePages = [:]
				for window in wallpaperWindows {
					window.stopMovie()
					window.orderOut(self)
				}

				webViewController.loadURL("about:blank")
				for surface in secondarySurfaces.values {
					surface.controller.loadURL("about:blank")
				}
			}
		}
	}

	var isScreenLocked = false

	var isManuallyDisabled = false {
		didSet {
			setEnabledStatus()
		}
	}

	var reloadTimer: Timer?

	var webViewError: Error? {
		didSet {
			if let webViewError {
				statusItemButton.toolTip = "Error: \(webViewError.localizedDescription)"

				// TODO: There's a macOS bug that makes it black instead of a color.
//				statusItemButton.contentTintColor = .systemRed

				// TODO: Also present the error when the user just added it from the input box as then it's also "interactive".
				if
					isBrowsingMode,
					!webViewError.localizedDescription.contains("No internet connection")
				{
					webViewError.presentAsModal()
				}

				return
			}

			statusItemButton.contentTintColor = nil
		}
	}

	private init() {
		DispatchQueue.main.async { [self] in
			didLaunch()
		}
	}

	private func didLaunch() {
		_ = statusItemButton
		setUpEvents()
		refreshWallpaperLayout()
		showWelcomeScreenIfNeeded()

		#if DEBUG
//		SSApp.showSettingsWindow()
//		Constants.openWebsitesWindow()
		#endif
	}

	func handleMenuBarIcon() {
		statusItem.isVisible = true

		delay(.seconds(5)) { [self] in
			guard Defaults[.hideMenuBarIcon] else {
				return
			}

			statusItem.isVisible = false
		}
	}

	func handleAppReopen() {
		handleMenuBarIcon()
		SSApp.showSettingsWindow()
	}

	func setEnabledStatus() {
		isEnabled = !isManuallyDisabled && !isScreenLocked && !(Defaults[.deactivateOnBattery] && powerSourceWatcher?.powerSource.isUsingBattery == true)
	}

	func resetTimer() {
		reloadTimer?.invalidate()
		reloadTimer = nil

		guard
			isEnabled,
			!isBrowsingMode,
			!showingMovie,
			let reloadInterval = Defaults[.reloadInterval]
		else {
			return
		}

		reloadTimer = Timer.scheduledTimer(withTimeInterval: reloadInterval, repeats: true) { [self] _ in
			Task { @MainActor in
				reloadWebsite()
			}
		}
	}

	func updateWindowAppearance() {
		for window in wallpaperWindows {
			window.collectionBehavior.toggleExistence(.canJoinAllSpaces, shouldExist: Defaults[.showOnAllSpaces])
			window.alphaValue = !showingMovie && isBrowsingMode ? 1 : Defaults[.opacity]

			if isEnabled, window.isVisible {
				window.isInteractive = !showingMovie && isBrowsingMode
			}
		}

		if isEnabled, !showingMovie, isBrowsingMode, !wallpaperWindows.contains(where: \.isKeyWindow) {
			desktopWindow.makeKey()
		}
	}

	func refreshWallpaperLayout() {
		let screens = WallpaperLayout.selectedScreens

		guard let first = screens.first else {
			primaryDisplayID = nil
			motionSummary = "Waiting for a display"
			activePages = [:]
			// Clear the requested URL too, so reconnecting reloads even at the same size.
			webViewController.loadURL("about:blank")
			for surface in secondarySurfaces.values { surface.controller.loadURL("about:blank") }
			for window in wallpaperWindows {
				window.stopMovie()
				window.orderOut(self)
			}
			return
		}

		primaryDisplayID = first.uuid
		let frames = screens.map(WallpaperLayout.frame(for:))
		let spanGeometry = WallpaperGeometry(frames: frames)
		let clip = Defaults[.motionID].flatMap { MotionLibrary.current.clip(id: $0) }
		let layout = showingMovie
			? Defaults[.motionLayout].resolved(frames: frames, importedAspect: clip?.importedAspect)
			: Defaults[.wallpaperLayout]
		let scale = screens.map(\.backingScaleFactor).max() ?? 1
		spanFormat = layout == .span ? .best(for: spanGeometry.bounds.size, scale: scale) : nil
		individualFormats.removeAll()
		for screen in screens {
			guard let id = screen.uuid else { continue }
			individualFormats[id] = .best(for: WallpaperLayout.frame(for: screen).size, scale: screen.backingScaleFactor)
		}
		if showingMovie {
			let size = layout == .span ? spanGeometry.bounds.size : frames[0].size
			let uniform = Set(screens.map(\.backingScaleFactor)).count == 1
			let ratio = layout == .span ? scale : first.backingScaleFactor
			let pixels = "\(Int(size.width * ratio)) × \(Int(size.height * ratio))"
			switch layout {
			case .span: motionSummary = "Spanning \(screens.count) displays" + (uniform ? " · \(pixels)" : " · mixed scales")
			case .normal: motionSummary = "One display · \(pixels)"
			default: motionSummary = screens.count == 1 ? "One display · \(pixels)" : "Repeating on \(screens.count) displays"
			}
		}
		isSpanSplitAcrossWindows = layout == .span && WallpaperGeometry.spansWithWindowPerDisplay(
			scales: screens.map(\.backingScaleFactor),
			displaysHaveSeparateSpaces: NSScreen.screensHaveSeparateSpaces
		)

		if isSpanSplitAcrossWindows {
			desktopWindow.apply(spanGeometry, showing: frames[0])
		} else if layout == .span {
			desktopWindow.apply(spanGeometry)
		} else {
			desktopWindow.apply(WallpaperGeometry(frames: [frames[0]]))
		}
		webViewController.wallpaperLayout = layout

		let additionalScreens = layout == .normal || (layout == .span && !isSpanSplitAcrossWindows) ? [] : Array(screens.dropFirst())
		let additionalIDs = Set(additionalScreens.compactMap(\.uuid))

		for id in Array(secondarySurfaces.keys) where !additionalIDs.contains(id) {
			let removed = secondarySurfaces.removeValue(forKey: id)
			removed?.controller.cancelRetry()
			removed?.window.stopMovie()
			removed?.window.close()
		}

		for screen in additionalScreens {
			guard let id = screen.uuid else {
				continue
			}
			let surface = secondarySurfaces[id] ?? WallpaperSurface()
			surface.controller.wallpaperLayout = layout
			let frame = WallpaperLayout.frame(for: screen)
			if isSpanSplitAcrossWindows {
				surface.window.apply(spanGeometry, showing: frame)
			} else {
				surface.window.apply(WallpaperGeometry(frames: [frame]))
			}
			secondarySurfaces[id] = surface
		}

		spanViewport = layout == .span ? spanGeometry.bounds.size : nil

		guard isEnabled else {
			return
		}

		sharedSpan = layout == .span && !isSpanSplitAcrossWindows
		var pages = secondarySurfaces.mapValues(\.controller)
		if let primaryDisplayID { pages[primaryDisplayID] = webViewController }
		activePages = showingMovie ? [:] : pages
		loadUserURL(force: false)
		for window in wallpaperWindows where !window.isVisible {
			window.collectionBehavior.toggleExistence(.canJoinAllSpaces, shouldExist: Defaults[.showOnAllSpaces])
			window.orderBack(self)
		}
		updateWindowAppearance()
	}

	func recreateWebViewAndReload() {
		if isEnabled {
			loadUserURL(recreate: true)
		} else {
			recreateOnEnable = true
		}
	}

	func reloadWebsite() {
		loadUserURL()
	}

	func loadUserURL(force: Bool = true, recreate: Bool = false) {
		guard isEnabled else {
			return
		}

		motionError = nil
		if let id = Defaults[.motionID] {
			guard !NSScreen.screens.isEmpty else { return }
			// Website preferences may change while their views are detached.
			recreateOnEnable = true
			let clip = MotionLibrary.current.clip(id: id)
			statusItemButton.toolTip = clip?.title
			var shared = MotionPlaybackGroup()
			func display(on window: DesktopWindow, using controller: WebViewController, displayID: UUID?) {
				let format = spanFormat ?? displayID.flatMap { individualFormats[$0] } ?? .hd
				let sources = clip?.sources(for: format) ?? []
				if controller.requestedURL?.absoluteString != "about:blank" {
					controller.loadURL("about:blank")
				}
				guard let source = sources.first, FileManager.default.isReadableFile(atPath: source.path) else {
					window.setWebView(controller.webView)
					motionError = "Video unavailable. Choose another wallpaper."
					return
				}
				if force { window.stopMovie() }
				let playback = window.showMovie(sources, sharing: &shared)
				playback.onFailure = { [weak self] in
					self?.motionError = "Video unavailable. Choose another wallpaper."
				}
			}
			display(on: desktopWindow, using: webViewController, displayID: primaryDisplayID)
			for (id, surface) in secondarySurfaces {
				display(on: surface.window, using: surface.controller, displayID: id)
			}
			return
		}

		let websites = WebsitesController.shared
		let assignments = Defaults[.wallpaperWebsiteIDs]
		func website(for id: UUID?) -> Website? {
			if
				let assignedID = Defaults[.wallpaperLayout].assignedWebsiteID(for: id, assignments: assignments),
				let assigned = websites.all.first(where: { $0.id == assignedID })
			{
				return assigned
			}
			return websites.current
		}

		let shouldRecreate = recreate || recreateOnEnable
		recreateOnEnable = false
		do {
			try displayWebsite(website(for: primaryDisplayID), on: desktopWindow, using: webViewController, force: force, recreate: shouldRecreate)
			for (id, surface) in secondarySurfaces {
				try displayWebsite(website(for: id), on: surface.window, using: surface.controller, force: force, recreate: shouldRecreate)
			}
		} catch {
			error.presentAsModal()
		}
	}

	private func displayWebsite(
		_ website: Website?,
		on window: DesktopWindow,
		using controller: WebViewController,
		force: Bool,
		recreate: Bool
	) throws {
		if recreate || controller.website != website {
			controller.website = website
			controller.recreateWebView()
		}
		window.setWebView(controller.webView)

		let address = try website.map { try replacePlaceholders(of: $0.url, viewport: spanViewport ?? window.frame.size) } ?? URL("about:blank")
		if force || controller.requestedURL != address {
			if controller === webViewController {
				webViewError = nil
			}
			controller.loadURL(address)
		}
	}

	func toggleBrowsingMode() {
		guard !showingMovie else { return }
		Defaults[.isBrowsingMode].toggle()
	}

	func replacePlaceholders(of url: URL) throws -> URL? {
		guard !WallpaperLayout.selectedScreens.isEmpty else {
			return nil
		}

		return try replacePlaceholders(of: url, viewport: spanViewport ?? desktopWindow.frame.size)
	}

	/**
	Hold off sleep while Webby runs, as chosen in General settings.

	“Keep the computer awake” still lets the display sleep and the screen saver start. Keeping the display awake also stops the screen saver from starting, like a playing video does.
	*/
	func updateKeepAwake() {
		if keepAwakeAssertion != 0 {
			IOPMAssertionRelease(keepAwakeAssertion)
			keepAwakeAssertion = 0
		}

		let type: String
		switch Defaults[.keepAwake] {
		case .off:
			return
		case .system:
			type = kIOPMAssertionTypePreventUserIdleSystemSleep
		case .systemAndDisplay:
			type = kIOPMAssertionTypePreventUserIdleDisplaySleep
		}

		var assertion = IOPMAssertionID(0)
		if IOPMAssertionCreateWithName(type as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), "Webby keep awake setting" as CFString, &assertion) == kIOReturnSuccess {
			keepAwakeAssertion = assertion
		}
	}

	private func replacePlaceholders(of url: URL, viewport: CGSize) throws -> URL {
		try url
			.replacingPlaceholder("[[screenWidth]]", with: String(format: "%.0f", viewport.width))
			.replacingPlaceholder("[[screenHeight]]", with: String(format: "%.0f", viewport.height))
	}
}
