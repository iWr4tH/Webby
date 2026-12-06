import Cocoa

extension AppState {
	func showWelcomeScreenIfNeeded() {
		guard SSApp.isFirstLaunch else {
			return
		}

		SSApp.forceActivate()

		NSAlert.showModal(
			title: "Welcome to Webby",
			message:
				"""
				Open Webby in the menu bar and choose “Add Website…” to set a live wallpaper.

				Choose displays and a layout in Settings. Use Browsing Mode to interact with a page or sign in.
				""",
			buttonTitles: ["Get Started"]
		)

		delay(.seconds(1)) { [self] in
			statusItemButton.performClick(nil)
		}
	}
}
