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
				Open Wallpaper Settings and choose “Moving Wallpapers…” to preview a built-in scene or import an MP4. You can also add a website.

				Settings has a Wallpaper tab for displays and layout, and a Screen Saver tab for the screen saver’s own website. Use Browsing Mode to interact with a page or sign in.
				""",
			buttonTitles: ["Get Started"]
		)

		delay(.seconds(1)) {
			SSApp.showSettings(.wallpaper)
		}
	}
}
