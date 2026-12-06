import SwiftUI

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

	private var primaryDisplayID: UUID?
	private var recreateOnEnable = false
	private var secondarySurfaces = [UUID: WallpaperSurface]()
	private var wallpaperWindows: [DesktopWindow] {
		[desktopWindow] + secondarySurfaces.values.map(\.window)
	}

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
				for window in wallpaperWindows {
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
			window.alphaValue = isBrowsingMode ? 1 : Defaults[.opacity]

			if isEnabled, window.isVisible {
				window.isInteractive = isBrowsingMode
			}
		}

		if isEnabled, isBrowsingMode, !wallpaperWindows.contains(where: \.isKeyWindow) {
			desktopWindow.makeKey()
		}
	}

	func refreshWallpaperLayout() {
		let layout = Defaults[.wallpaperLayout]
		let screens = WallpaperLayout.selectedScreens

		guard let first = screens.first else {
			for window in wallpaperWindows {
				window.orderOut(self)
			}
			return
		}

		primaryDisplayID = first.uuid
		let firstFrame = WallpaperLayout.frame(for: first)
		let primaryFrames = layout == .span ? screens.map(WallpaperLayout.frame(for:)) : [firstFrame]
		desktopWindow.apply(WallpaperGeometry(frames: primaryFrames))
		webViewController.wallpaperLayout = layout

		let additionalScreens = layout == .normal || layout == .span ? [] : Array(screens.dropFirst())
		let additionalIDs = Set(additionalScreens.compactMap(\.uuid))

		for id in Array(secondarySurfaces.keys) where !additionalIDs.contains(id) {
			secondarySurfaces.removeValue(forKey: id)?.window.close()
		}

		for screen in additionalScreens {
			guard let id = screen.uuid else {
				continue
			}
			let surface = secondarySurfaces[id] ?? WallpaperSurface()
			surface.controller.wallpaperLayout = layout
			surface.window.apply(WallpaperGeometry(frames: [WallpaperLayout.frame(for: screen)]))
			secondarySurfaces[id] = surface
		}

		guard isEnabled else {
			return
		}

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

		let websites = WebsitesController.shared
		let assignments = Defaults[.wallpaperWebsiteIDs]
		func website(for id: UUID?) -> Website? {
			if
				Defaults[.wallpaperLayout] != .span,
				let id,
				let assignedID = assignments[id.uuidString],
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
			window.setWebView(controller.webView)
		}

		let address = try website.map { try replacePlaceholders(of: $0.url, viewport: window.frame.size) } ?? URL("about:blank")
		if force || controller.requestedURL != address {
			if controller === webViewController {
				webViewError = nil
			}
			controller.loadURL(address)
		}
	}

	func toggleBrowsingMode() {
		Defaults[.isBrowsingMode].toggle()
	}

	func replacePlaceholders(of url: URL) throws -> URL? {
		guard !WallpaperLayout.selectedScreens.isEmpty else {
			return nil
		}

		return try replacePlaceholders(of: url, viewport: desktopWindow.frame.size)
	}

	private func replacePlaceholders(of url: URL, viewport: CGSize) throws -> URL {
		try url
			.replacingPlaceholder("[[screenWidth]]", with: String(format: "%.0f", viewport.width))
			.replacingPlaceholder("[[screenHeight]]", with: String(format: "%.0f", viewport.height))
	}
}
