import SwiftUI
import LaunchAtLogin
import KeyboardShortcuts

struct SettingsScreen: View {
	@Default(.settingsTab) private var selection
	@State private var hostingWindow: NSWindow?

	var body: some View {
		TabView(selection: $selection) {
			WallpaperSettings()
				.tabItem { Label("Wallpaper", systemImage: "photo.on.rectangle") }
				.tag(SettingsTab.wallpaper)
			ScreenSaverSettings()
				.tabItem { Label("Screen Saver", systemImage: "sparkles.tv") }
				.tag(SettingsTab.screenSaver)
			GeneralSettings()
				.tabItem { Label("General", systemImage: "gearshape") }
				.tag(SettingsTab.general)
			ShortcutsSettings()
				.tabItem { Label("Shortcuts", systemImage: "command") }
				.tag(SettingsTab.shortcuts)
		}
		.formStyle(.grouped)
		.frame(width: 500)
		.fixedSize()
		.bindHostingWindow($hostingWindow)
		.onChange(of: hostingWindow, initial: true) { _, window in
			guard let window else { return }
			window.level = .normal
			window.styleMask.insert(.miniaturizable)
			// SwiftUI's Settings scene hides the standard minimize control.
			window.standardWindowButton(.miniaturizeButton)?.isHidden = false
			window.standardWindowButton(.miniaturizeButton)?.isEnabled = true
		}
	}
}

extension SSApp {
	/// Open settings on a specific tab, such as from the menu bar or the Dock.
	@MainActor
	static func showSettings(_ tab: SettingsTab) {
		Defaults[.settingsTab] = tab
		showSettingsWindow()
	}
}

private struct WallpaperSettings: View {
	@Default(.motionID) private var motionID
	@Default(.motionLayout) private var motionLayout
	@ObservedObject private var app = AppState.shared
	@State private var gallery = false
	@State private var active: MotionClip?

	var body: some View {
		Form {
			Section {
				Picker("Wallpaper source", selection: Binding(
					get: { motionID != nil || gallery },
					set: { moving in
						if moving { gallery = true } else { motionID = nil }
					}
				)) {
					Text("Website").tag(false)
					Text("Moving Wallpaper").tag(true)
				}
				.labelsHidden().pickerStyle(.segmented)
				.sheet(isPresented: $gallery) {
					MotionGallery(activeID: motionID, lastID: Defaults[.lastMotionID], layout: motionLayout, screens: {
						WallpaperLayout.motionScreens.map {
							MotionDisplay(frame: WallpaperLayout.frame(for: $0), scale: $0.backingScaleFactor)
						}
					}) { motionID = $0 }
				}
				.task(id: motionID) {
					let id = motionID
					let clip = await Task.detached { id.flatMap { MotionLibrary.current.clip(id: $0) } }.value
					if !Task.isCancelled { active = clip }
				}
				if let motionID {
					HStack(spacing: 12) {
						if let active, active.id == motionID {
							MotionThumbnail(clip: active)
								.frame(width: 94, height: 56).clipShape(RoundedRectangle(cornerRadius: 7))
						}
						VStack(alignment: .leading, spacing: 4) {
							Text(active?.id == motionID ? active?.title ?? "Unavailable" : "Moving Wallpaper")
								.font(.headline).lineLimit(1).truncationMode(.middle)
							Text(app.motionSummary).font(.callout).monospacedDigit().foregroundStyle(.secondary)
						}
						Spacer()
						Button("Choose…") { gallery = true }
							.accessibilityLabel("Choose moving wallpaper")
					}
					if let error = app.motionError { Text(error).foregroundStyle(.red) }
				} else {
					WallpaperWebsiteSetting()
				}
			} header: {
				Text("Source")
			}
			Section {
				WallpaperDisplaySettings()
			} header: {
				Text("Displays and layout")
			}
			Section {
				if motionID == nil { ReloadIntervalSetting() }
				OpacitySetting()
				ShowOnAllSpacesSetting()
				Defaults.Toggle("Extend behind the menu bar", key: .extendWebbyBelowMenuBar)
				Defaults.Toggle("Deactivate while on battery", key: .deactivateOnBattery)
			} header: {
				Text("Behavior")
			}
		}
	}
}

private struct WallpaperWebsiteSetting: View {
	@Default(.websites) private var websites

	var body: some View {
		if websites.isEmpty {
			Text("Add a website to show it as your wallpaper.")
				.foregroundStyle(.secondary)
		} else {
			Picker("Main website", selection: Binding {
				WebsitesController.shared.current?.id
			} set: { id in
				if let website = websites.first(where: { $0.id == id }) {
					WebsitesController.shared.current = website
				}
			}) {
				ForEach(websites) { website in
					Text(website.menuTitle).tag(Optional(website.id))
				}
			}
			.help("Shown on every selected display that doesn’t have its own website, and across all displays in Span.")
		}
		HStack {
			Button("Add Website…") {
				Constants.openWebsitesWindow()
				NotificationCenter.default.post(name: .showAddWebsiteDialog, object: nil)
			}
			Button("Manage Websites…") {
				Constants.openWebsitesWindow()
			}
		}
	}
}

private struct GeneralSettings: View {
	@Default(.showInDock) private var showInDock

	var body: some View {
		Form {
			Section {
				LaunchAtLogin.Toggle()
				KeepAwakeSetting()
			}
			Section {
				Toggle("Show in Dock", isOn: Binding(
					get: { showInDock },
					set: { visible in
						let window = NSApp.keyWindow
						guard SSApp.applyDockVisibility(visible) else { return }
						showInDock = visible
						// Changing to accessory can hide the active Settings window.
						DispatchQueue.main.async {
							SSApp.forceActivate()
							window?.makeKeyAndOrderFront(nil)
						}
					}
				))
				.help("The menu bar icon stays available when you close Settings.")
				Defaults.Toggle("Mute audio", key: .muteAudio)
					.help("Mutes sound from wallpaper websites. The screen saver is always muted.")
			}
			Section {
				BringBrowsingModeToFrontSetting()
				OpenExternalLinksInBrowserSetting()
				Defaults.Toggle("Allow pointer lock", key: .allowPointerLock)
					.help("Allows websites to capture the mouse cursor, for example, for games. This only applies while browsing mode is active.")
			} header: {
				Text("Browsing mode")
			}
			Section {
				UpdateCheckSetting()
			}
			Section {} footer: {
				ClearWebsiteDataSetting()
					.controlSize(.small)
			}
		}
	}
}

private struct UpdateCheckSetting: View {
	@State private var checking = false
	@State private var status: String?
	@State private var download: URL?
	private let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""

	var body: some View {
		LabeledContent("Webby version", value: version)
		Button("Check for Updates") {
			Task { await check() }
		}
		.disabled(checking)

		if let status {
			Text(status)
				.font(.callout)
				.foregroundStyle(.secondary)
		}
		if let download {
			Link("Open Download", destination: download)
		}
		Button("Report a Problem…") {
			WebbyProblemReport.currentURL.open()
		}
		.help("Opens a prefilled GitHub issue in your browser with Webby’s version and your macOS version. Nothing is sent until you submit it.")
	}

	@MainActor
	private func check() async {
		guard !checking else { return }
		checking = true
		status = "Checking GitHub…"
		download = nil
		defer { checking = false }

		do {
			switch try await WebbyUpdateCheck.fetch(installedVersion: version) {
			case .current:
				status = "You’re up to date."
			case .missingDownload:
				status = "A newer version is listed, but there’s no download for this Mac yet."
			case .available(let version, let isPreview, let url):
				status = isPreview ? "Webby \(version) Preview is available." : "Webby \(version) is available."
				download = url
			}
		} catch {
			status = "Couldn’t check GitHub. Try again in a moment."
		}
	}
}

private struct KeepAwakeSetting: View {
	@Default(.keepAwake) private var keepAwake

	var body: some View {
		Picker("Keep awake", selection: $keepAwake) {
			ForEach(KeepAwake.allCases) {
				Text($0.title).tag($0)
			}
		}
		Text(description)
			.font(.callout)
			.foregroundStyle(.secondary)
	}

	private var description: String {
		switch keepAwake {
		case .off:
			"Your Mac sleeps on its normal schedule."
		case .system:
			"While Webby is running, your Mac won’t go to sleep on its own. The display can still turn off and the screen saver can still start."
		case .systemAndDisplay:
			"While Webby is running, your Mac and its display stay on. macOS won’t start the screen saver while the display is kept on."
		}
	}
}

private struct ShortcutsSettings: View {
	var body: some View {
		Form {
			KeyboardShortcuts.Recorder("Toggle enabled state", name: .toggleEnabled)
			KeyboardShortcuts.Recorder("Toggle browsing mode", name: .toggleBrowsingMode)
			KeyboardShortcuts.Recorder("Reload website", name: .reload)
			KeyboardShortcuts.Recorder("Next website", name: .nextWebsite)
			KeyboardShortcuts.Recorder("Previous website", name: .previousWebsite)
			KeyboardShortcuts.Recorder("Random website", name: .randomWebsite)
		}
	}
}

private struct ShowOnAllSpacesSetting: View {
	var body: some View {
		Defaults.Toggle(
			"Show on all spaces",
			key: .showOnAllSpaces
		)
		.help("While disabled, Webby will display the website on the space that is active at launch.")
	}
}

private struct BringBrowsingModeToFrontSetting: View {
	var body: some View {
		// TODO: Find a better title for this.
		Defaults.Toggle(
			"Bring browsing mode to the front",
			key: .bringBrowsingModeToFront
		)
		.help("Keep the website above all other windows while browsing mode is active.")
	}
}

private struct OpenExternalLinksInBrowserSetting: View {
	var body: some View {
		Defaults.Toggle(
			"Open external links in default browser",
			key: .openExternalLinksInBrowser
		)
		.help("If a website requires login, you should disable this setting while logging in as the website might require you to navigate to a different page, and you don't want that to open in a browser instead of Webby.")
	}
}

private struct OpacitySetting: View {
	@Default(.opacity) private var opacity

	var body: some View {
		Slider(
			value: $opacity,
			in: 0.1...1,
			step: 0.1
		) {
			Text("Opacity")
		}
		.help("Browsing mode always uses full opacity.")
	}
}

private struct ReloadIntervalSetting: View {
	private static let defaultReloadInterval = 60.0
	private static let minimumReloadInterval = 0.1

	@Default(.reloadInterval) private var reloadInterval
	@FocusState private var isTextFieldFocused: Bool

	// TODO: Improve VoiceOver accessibility for this control.
	var body: some View {
		LabeledContent("Reload every") {
			HStack {
				TextField(
					"",
					value: reloadIntervalInMinutes,
					format: .number.grouping(.never).precision(.fractionLength(1))
				)
				.labelsHidden()
				.focused($isTextFieldFocused)
				.frame(width: 40)
				.disabled(reloadInterval == nil)
				Stepper(
					"",
					value: reloadIntervalInMinutes.didSet { _ in
						// We have to unfocus the text field because sometimes it's in a state where it does not update the value. Some kind of bug with the formatter. (macOS 12.4)
						isTextFieldFocused = false
					},
					in: Self.minimumReloadInterval...(.greatestFiniteMagnitude),
					step: 1
				)
				.labelsHidden()
				.disabled(reloadInterval == nil)
				Text("minutes")
					.textSelection(.disabled)
			}
			.contentShape(.rect)
			Toggle("Reload every", isOn: $reloadInterval.isNotNil(trueSetValue: Self.defaultReloadInterval))
				.labelsHidden()
				.controlSize(.mini)
				.toggleStyle(.switch)
		}
		.accessibilityLabel("Reload interval in minutes")
		.contentShape(.rect)
	}

	private var reloadIntervalInMinutes: Binding<Double> {
		$reloadInterval.withDefaultValue(Self.defaultReloadInterval).secondsToMinutes
	}

	// TODO: We don't use this binding as it causes the toggle to not always work because of some weirdities with the formatter. (macOS 12.4)
//	private var hasInterval: Binding<Bool> {
//		$reloadInterval.isNotNil(trueSetValue: Self.defaultReloadInterval)
//	}
}

private struct WallpaperHealth: View {
	@ObservedObject var controller: WebViewController
	let shared: Bool

	var body: some View {
		HStack {
			Text(controller.health).foregroundStyle(.secondary)
			Button(shared ? "Reload Span" : "Reload") { controller.reloadWallpaper() }
				.disabled(controller.website == nil)
		}
		.font(.callout)
	}
}

private struct WallpaperDisplaySettings: View {
	@ObservedObject private var app = AppState.shared
	@ObservedObject private var displayWrapper = Display.observable
	@Default(.wallpaperDisplayIDs) private var savedDisplayIDs
	@Default(.wallpaperLayout) private var layout
	@Default(.motionLayout) private var motionLayout
	@Default(.motionDisplayIDs) private var motionIDs
	@Default(.motionID) private var motionID
	@Default(.wallpaperWebsiteIDs) private var assignments
	@Default(.websites) private var websites

	var body: some View {
		let displays = displayWrapper.wrappedValue.all
		let moving = motionID != nil
		let selected = moving ? (motionIDs ?? displays.map(\.id)) : (savedDisplayIDs ?? WallpaperLayout.initialDisplayIDs)
		let selectedCount = displays.filter { selected.contains($0.id) }.count

		Picker("Layout", selection: moving ? $motionLayout : $layout) {
			ForEach(WallpaperLayout.allCases.filter { moving ? $0.effective(moving: true) == $0 : $0 != .automatic }) {
				Text($0.title).tag($0)
			}
		}
		Text(moving ? motionLayout.motionDescription : layout.description)
			.font(.callout)
			.foregroundStyle(.secondary)

		ForEach(displays) { display in
			HStack {
				Toggle(isOn: Binding {
					selected.contains(display.id)
				} set: { enabled in
					var ids = selected
					if enabled {
						if !ids.contains(display.id) {
							ids.append(display.id)
						}
					} else {
						ids.removeAll { $0 == display.id }
					}
					if moving {
						motionIDs = displays.allSatisfy { ids.contains($0.id) } ? nil : ids
					} else {
						savedDisplayIDs = ids
					}
				}) {
					Text(displayTitle(display, in: displays))
				}
				.toggleStyle(.checkbox)
				.disabled(selectedCount == 1 && selected.contains(display.id))
				if !moving, layout.allowsWebsitePerDisplay, !websites.isEmpty {
					Spacer()
					Picker("Website for \(displayTitle(display, in: displays))", selection: Binding {
						websites.contains { $0.id == assignments[display.id.uuidString] } ? assignments[display.id.uuidString] : nil
					} set: { assignments[display.id.uuidString] = $0 }) {
						Text("Main website").tag(nil as UUID?)
						Divider()
						ForEach(websites) { website in
							Text(website.menuTitle).tag(Optional(website.id))
						}
					}
					.labelsHidden()
					.frame(maxWidth: 210)
					.disabled(!selected.contains(display.id))
				}
			}
		}

		ForEach(displays) { display in
			if let controller = app.activePages[display.id] {
				HStack {
					Text(app.sharedSpan ? "All spanned displays" : displayTitle(display, in: displays))
					Spacer()
					WallpaperHealth(controller: controller, shared: app.sharedSpan)
				}
			}
		}

		if selectedCount == 0 && !displays.isEmpty {
			Text("Webby is using the primary display until a selected display reconnects.")
				.font(.callout)
				.foregroundStyle(.secondary)
		}

		IdentifyDisplaysButton(displays: displays)
	}
}

private func displayTitle(_ display: Display, in displays: [Display]) -> String {
	let number = (displays.firstIndex { $0.id == display.id } ?? 0) + 1
	return "\(number). \(display.localizedName)"
}

private struct IdentifyDisplaysButton: View {
	let displays: [Display]

	var body: some View {
		Button("Identify Displays") {
			WebbyIdentifyDisplays(displays.compactMap(\.screen))
		}
		.help("Show each display’s number on its screen for three seconds.")
		.disabled(displays.isEmpty)
	}
}

private struct ScreenSaverSettings: View {
	@ObservedObject private var displayWrapper = Display.observable
	@ObservedObject private var sync = ScreenSaverSync.shared
	@Default(.saverSettingsRevision) private var revision
	@State private var website = ""
	@State private var span = false
	@State private var displayWebsites = [String: String]()
	@State private var loadedRevision = -1.0
	@State private var message: String?

	var body: some View {
		let displays = displayWrapper.wrappedValue.all

		Form {
			Section {
				TextField("Website", text: $website, prompt: Text("https://example.org"))
					.onSubmit(save)
				Text("The screen saver uses its own website and a fresh, muted browser session each time. Choose a page that opens without signing in.")
					.font(.callout)
					.foregroundStyle(.secondary)
			} header: {
				Text("Website")
			}
			Section {
				Toggle("Span one website across all displays", isOn: $span)
				Text(span
					? "One page stretches across every display. Websites by display are kept for when Span is off."
					: "Each display shows its own page. Enter a website beside a display to give it a different one.")
					.font(.callout)
					.foregroundStyle(.secondary)
				if !span {
					ForEach(displays) { display in
						TextField(displayTitle(display, in: displays), text: Binding {
							displayWebsites[display.id.uuidString] ?? ""
						} set: {
							displayWebsites[display.id.uuidString] = $0
						}, prompt: Text("Same as the main website"))
						.onSubmit(save)
					}
				}
				IdentifyDisplaysButton(displays: displays)
			} header: {
				Text("Displays")
			}
			Section {
				HStack {
					if let message {
						Text(message)
							.font(.callout)
							.foregroundStyle(.secondary)
					}
					Spacer()
					Button("Save", action: save)
						.keyboardShortcut(.defaultAction)
				}
			}
			Section {
				HStack {
					Button("Install Screen Saver…") {
						ScreenSaverInstaller.install()
					}
					.disabled(!ScreenSaverInstaller.isBundled)
					.help("Adds Webby to the screen savers in System Settings.")
					Button("Open Screen Saver Settings…") {
						ScreenSaverInstaller.openSystemSettings()
					}
				}
				Text("Choose Webby in System Settings, then set when it starts with the screen saver timer there. If a display shows a different screen saver, choose Webby for that display too.")
					.font(.callout)
					.foregroundStyle(.secondary)
				Text(connectionDescription)
					.font(.callout)
					.foregroundStyle(.secondary)
			} header: {
				Text("macOS screen saver")
			}
		}
		.onAppear(perform: load)
		.onChange(of: revision) { _ in load() }
	}

	private var connectionDescription: String {
		if let lastContact = sync.lastContact {
			return "The screen saver last picked up its settings from Webby \(lastContact.formatted(.relative(presentation: .named)))."
		}

		return "Keep Webby running so the screen saver can pick up these settings when it starts. Its Options button in System Settings edits the same settings."
	}

	private func load() {
		guard revision != loadedRevision else {
			return
		}

		let settings = ScreenSaverSync.shared.current
		website = settings.website
		span = settings.span
		displayWebsites = settings.displayWebsites
		loadedRevision = revision
	}

	private func save() {
		let address = website.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !WebbyMissingSpanAddress(span, address) else {
			message = "Enter a main website for Span."
			return
		}
		guard address.isEmpty || ScreenSaverInstaller.isValidAddress(address) else {
			message = "Enter a complete website address that starts with http:// or https://."
			return
		}

		var assigned = [String: String]()
		for (id, value) in displayWebsites {
			let value = value.trimmingCharacters(in: .whitespacesAndNewlines)
			guard !value.isEmpty else {
				continue
			}

			guard ScreenSaverInstaller.isValidAddress(value) else {
				message = "Enter a complete website address for each display, or leave it blank."
				return
			}

			assigned[id] = value
		}

		ScreenSaverSync.shared.save(website: address, span: span, displayWebsites: assigned)
		loadedRevision = Defaults[.saverSettingsRevision]
		website = address
		displayWebsites = assigned
		message = "Saved."
	}
}

enum ScreenSaverInstaller {
	static var bundledSaver: URL? {
		Bundle.main.url(forResource: "Webby", withExtension: "saver")
	}

	static var isBundled: Bool { bundledSaver != nil }

	/// Opens the bundled Webby.saver, which asks macOS to install it for the current user.
	@MainActor
	static func install() {
		guard let bundledSaver else {
			return
		}

		NSWorkspace.shared.open(bundledSaver)
	}

	@MainActor
	static func openSystemSettings() {
		let addresses = [
			"x-apple.systempreferences:com.apple.ScreenSaver-Settings.extension",
			"x-apple.systempreferences:com.apple.preference.desktopscreeneffect"
		]
		for address in addresses {
			if let url = URL(string: address), NSWorkspace.shared.open(url) {
				return
			}
		}
	}

	/// The same rule as the screen saver's own check: a complete http or https address without a username or password.
	static func isValidAddress(_ value: String) -> Bool {
		guard
			let components = URLComponents(string: value),
			let scheme = components.scheme?.lowercased(),
			["http", "https"].contains(scheme),
			components.host?.isEmpty == false,
			components.user == nil,
			components.password == nil
		else {
			return false
		}

		return true
	}
}

private struct ClearWebsiteDataSetting: View {
	@State private var hasCleared = false

	var body: some View {
		// Not marked as destructive as it should mostly be used when it's together with other buttons.
		Button("Clear all website data") {
			Task {
				hasCleared = true
				WebsitesController.shared.thumbnailCache.removeAllImages()
				await AppState.shared.webViewController.webView.clearWebsiteData()
			}
		}
		.help("Clears all cookies, local storage, caches, etc.")
		.disabled(hasCleared)
	}
}

#Preview {
	SettingsScreen()
}
