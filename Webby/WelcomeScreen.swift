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

				Settings has a Wallpaper tab for displays and layout, and a Screen Saver tab for the screen saver’s own website. Use Browsing Mode to interact with a page or sign in.
				""",
			buttonTitles: ["Get Started"]
		)

		delay(.seconds(1)) { [self] in
			statusItemButton.performClick(nil)
		}
	}
}
