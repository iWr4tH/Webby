import SwiftUI
import LaunchAtLogin
import KeyboardShortcuts

struct SettingsScreen: View {
	var body: some View {
		TabView {
			GeneralSettings()
				.settingsTabItem(.general)
			ShortcutsSettings()
				.settingsTabItem(.shortcuts)
			AdvancedSettings()
				.settingsTabItem(.advanced)
		}
		.formStyle(.grouped)
		.frame(width: 400)
		.fixedSize()
		.windowLevel(.floating + 1) // To ensure it's always above the Webby browser window.
	}
}

private struct GeneralSettings: View {
	var body: some View {
		Form {
			Section {
				LaunchAtLogin.Toggle()
			}
			Section {
				ReloadIntervalSetting()
				OpacitySetting()
			}
			Section {
				WallpaperDisplaySettings()
			} header: {
				Text("Wallpaper displays")
			}
			Section {
				ShowOnAllSpacesSetting()
				Defaults.Toggle("Extend behind the menu bar", key: .extendWebbyBelowMenuBar)
			}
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

private struct AdvancedSettings: View {
	var body: some View {
		Form {
			Section {
				BringBrowsingModeToFrontSetting()
				Defaults.Toggle("Deactivate while on battery", key: .deactivateOnBattery)
				OpenExternalLinksInBrowserSetting()
				Defaults.Toggle("Allow pointer lock", key: .allowPointerLock)
					.help("Allows websites to capture the mouse cursor, for example, for games. This only applies while browsing mode is active.")
				HideMenuBarIconSetting()
				Defaults.Toggle("Mute audio", key: .muteAudio)
			}
			Section {} // Padding
			Section {} footer: {
				ClearWebsiteDataSetting()
					.controlSize(.small)
			}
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

private struct HideMenuBarIconSetting: View {
	@State private var isShowingAlert = false

	var body: some View {
		Defaults.Toggle("Hide menu bar icon", key: .hideMenuBarIcon)
			.onChange {
				isShowingAlert = $0
			}
			.alert2(
				"If you need to access the Webby menu, launch the app again to reveal the menu bar icon for 5 seconds.",
				isPresented: $isShowingAlert
			)
	}
}

private struct WallpaperDisplaySettings: View {
	@ObservedObject private var displayWrapper = Display.observable
	@Default(.wallpaperDisplayIDs) private var savedDisplayIDs
	@Default(.wallpaperLayout) private var layout
	@State private var showsDisplayWebsites = false

	var body: some View {
		let displays = displayWrapper.wrappedValue.all
		let selected = savedDisplayIDs ?? WallpaperLayout.initialDisplayIDs
		let selectedCount = displays.filter { selected.contains($0.id) }.count

		LabeledContent("Displays") {
			Text("\(selectedCount) of \(displays.count) selected")
				.foregroundStyle(.secondary)
		}

		ForEach(displays) { display in
			Toggle(isOn: Binding {
				selected.contains(display.id)
			} set: { enabled in
				var ids = WallpaperLayout.selectedDisplayIDs
				if enabled {
					if !ids.contains(display.id) {
						ids.append(display.id)
					}
				} else {
					ids.removeAll { $0 == display.id }
				}
				savedDisplayIDs = ids
			}) {
				Text(displayTitle(display, in: displays))
			}
			.toggleStyle(.checkbox)
			.disabled(selectedCount == 1 && selected.contains(display.id))
		}

		Picker("Layout", selection: $layout) {
			ForEach(WallpaperLayout.allCases) {
				Text($0.title).tag($0)
			}
		}
		if selectedCount == 0 && !displays.isEmpty {
			Text("Webby is using the primary display until a selected display reconnects.")
				.font(.callout)
				.foregroundStyle(.secondary)
		}

		Text(layout.description)
			.font(.callout)
			.foregroundStyle(.secondary)

		IdentifyDisplaysButton(displays: displays)

		Button("Websites by display…") {
			showsDisplayWebsites = true
		}
		.disabled(layout == .span || displays.isEmpty)
		.sheet(isPresented: $showsDisplayWebsites) {
			WallpaperWebsiteSettings(displays: displays)
		}
	}
}

private func displayTitle(_ display: Display, in displays: [Display]) -> String {
	let number = (displays.firstIndex { $0.id == display.id } ?? 0) + 1
	return "\(display.localizedName) · \(number)"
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

private struct WallpaperWebsiteSettings: View {
	let displays: [Display]
	@Default(.wallpaperWebsiteIDs) private var assignments
	@Default(.websites) private var websites
	@Environment(\.dismiss) private var dismiss

	var body: some View {
		Form {
			Text("Wallpaper websites by display")
				.font(.headline)
			ForEach(displays) { display in
				let displayKey = display.id.uuidString
				Picker(displayTitle(display, in: displays), selection: Binding {
					websites.contains { $0.id == assignments[displayKey] } ? assignments[displayKey] : nil
				} set: { assignments[displayKey] = $0 }) {
					Text("Use active website").tag(nil as UUID?)
					ForEach(websites) { website in
						Text(website.menuTitle).tag(Optional(website.id))
					}
				}
			}
			Text("Each display can use a saved website or follow the active website in the Webby menu. Add websites from that menu.")
				.font(.callout)
				.foregroundStyle(.secondary)
			IdentifyDisplaysButton(displays: displays)
			Button("Done") { dismiss() }
				.keyboardShortcut(.defaultAction)
		}
		.formStyle(.grouped)
		.frame(width: 460, height: 320)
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
