import SwiftUI

/**
TODO macOS 16:
- Use `MenuBarExtra` and afterwards switch to `@Observable`.
- Remove `Combine` and `Defaults.publisher` usage.
- Remove `ensureRunning()` from some intents that don't require Webby to stay open.
- Focus filter support.
- Use SwiftUI for the desktop window and the web view.
*/

@main
struct AppMain: App {
	@NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
	@StateObject private var appState = AppState.shared

	init() {
		setUpConfig()
	}

	var body: some Scene {
		// The Websites window must stay closed at launch. `defaultLaunchBehavior(.suppressed)` needs macOS 15 and scene builders can't check availability, so Settings is listed first (SwiftUI auto-opens a window scene that comes first) and window restoration is off in `setUpConfig()`. Verify on macOS 14 and 15+ that no window opens at launch.
		Settings {
			SettingsScreen()
				.environmentObject(appState)
		}
		Window("Websites", id: "websites") {
			WebsitesScreen()
				.environmentObject(appState)
		}
		.windowToolbarStyle(.unifiedCompact)
		.windowResizability(.contentSize)
		.defaultPosition(.center)
	}

	private func setUpConfig() {
		UserDefaults.standard.register(defaults: [
			"NSApplicationCrashOnExceptions": true,
			// Don't reopen the Websites window from the previous session.
			"NSQuitAlwaysKeepsWindows": false
		])

		SSApp.setUpExternalEventListeners()
		ProcessInfo.processInfo.disableAutomaticTermination("")
		ProcessInfo.processInfo.disableSuddenTermination()
	}
}

extension SSApp {
	@MainActor
	static func applyDockVisibility(_ visible: Bool) -> Bool {
		let policy: NSApplication.ActivationPolicy = visible ? .regular : .accessory
		return NSApp.activationPolicy() == policy || NSApp.setActivationPolicy(policy)
	}
}

final class AppDelegate: NSObject, NSApplicationDelegate {
	// Without this, Webby quits when the screen is locked. (macOS 13.2)
	func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

	func applicationWillFinishLaunching(_ notification: Notification) {
		// Start as an agent so a hidden Dock icon never flashes at login.
		_ = SSApp.applyDockVisibility(Defaults[.showInDock])
		// It's important that this is here so it's registered in time.
		AppState.shared.setUpURLCommands()
	}

	// This is only run when the app is started when it's already running.
	func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
		AppState.shared.handleAppReopen()
		return false
	}
}
