import Cocoa
import Combine
import KeyboardShortcuts

extension AppState {
	func setUpEvents() {
		menu.onUpdate = { [self] in
			updateMenu()
		}

		NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)
			.sink { [self] _ in isEnabled = false }
			.store(in: &cancellables)

		webViewController.didLoadPublisher
			.sink { [self] result in
				guard isEnabled, !showingMovie, webViewController.loadedWebView != nil else { return }
				switch result {
				case .success:
					webViewError = nil
					statusItemButton.toolTip = webViewController.website?.tooltip
				case .failure(let error):
					webViewError = error
				}
			}
			.store(in: &cancellables)

		powerSourceWatcher?.didChangePublisher
			.sink { [self] _ in
				guard Defaults[.deactivateOnBattery] else {
					return
				}

				setEnabledStatus()
			}
			.store(in: &cancellables)

		SSEvents.deviceDidWake
			.sink { [self] in
				// NSScreen.publisher already refreshes the layout on wake. Keep
				// healthy movie players attached through that refresh.
				if !showingMovie { reloadWebsite() }
			}
			.store(in: &cancellables)

		SSEvents.isScreenLocked
			.sink { [self] in
				isScreenLocked = $0
				setEnabledStatus()
			}
			.store(in: &cancellables)

		Defaults.publisher(.motionID, options: [])
			.receive(on: DispatchQueue.main)
			.sink { [self] change in
				Defaults[.lastMotionID] = change.newValue ?? change.oldValue
				if showingMovie {
					Defaults[.isBrowsingMode] = false
					isBrowsingMode = false
				}
				resetTimer()
				refreshWallpaperLayout()
			}
			.store(in: &cancellables)

		Defaults.publisher(.websites, options: [])
			.receive(on: DispatchQueue.main)
			.sink { [self] in
				guard !showingMovie else { return }
				resetTimer()
				recreateWebViewAndReload()

				if $0.newValue.isEmpty {
					Defaults[.isBrowsingMode] = false
				}
			}
			.store(in: &cancellables)

		Defaults.publisher(.isBrowsingMode)
			.receive(on: DispatchQueue.main)
			.sink { [self] change in
				isBrowsingMode = change.newValue && !showingMovie
			}
			.store(in: &cancellables)

		Defaults.publisher(.hideMenuBarIcon)
			.sink { [self] _ in
				handleMenuBarIcon()
			}
			.store(in: &cancellables)

		Defaults.publisher(.opacity, options: [])
			.receive(on: DispatchQueue.main)
			.sink { [self] _ in updateWindowAppearance() }
			.store(in: &cancellables)

		Defaults.publisher(.reloadInterval)
			.sink { [self] _ in
				resetTimer()
			}
			.store(in: &cancellables)

		Publishers.Merge3(
			NSScreen.publisher,
			Defaults.publisher(.wallpaperDisplayIDs, options: []).filter { _ in Defaults[.motionID] == nil }.map { _ in () },
			Defaults.publisher(.extendWebbyBelowMenuBar, options: []).map { _ in () }
		)
			.receive(on: DispatchQueue.main)
			.sink { [self] in refreshWallpaperLayout() }
			.store(in: &cancellables)

		Publishers.Merge(
			Defaults.publisher(.motionDisplayIDs, options: []).map { _ in () },
			Defaults.publisher(.motionLayout, options: []).map { _ in () }
		)
			.receive(on: DispatchQueue.main)
			.sink { [self] in if showingMovie { refreshWallpaperLayout() } }
			.store(in: &cancellables)

		Defaults.publisher(.wallpaperWebsiteIDs, options: [])
			.receive(on: DispatchQueue.main)
			.sink { [self] _ in if !showingMovie { loadUserURL(force: false) } }
			.store(in: &cancellables)

		Defaults.publisher(.wallpaperLayout, options: [])
			.receive(on: DispatchQueue.main)
			.sink { [self] _ in
				guard !showingMovie else { return }
				refreshWallpaperLayout()
				reloadWebsite()
			}
			.store(in: &cancellables)

		Defaults.publisher(.keepAwake)
			.receive(on: DispatchQueue.main)
			.sink { [self] _ in updateKeepAwake() }
			.store(in: &cancellables)

		ScreenSaverSync.shared.start()

		Defaults.publisher(.deactivateOnBattery)
			.sink { [self] _ in
				setEnabledStatus()
			}
			.store(in: &cancellables)

		Publishers.Merge(
			Defaults.publisher(.showOnAllSpaces, options: []).map { _ in () },
			Defaults.publisher(.bringBrowsingModeToFront, options: []).map { _ in () }
		)
			.receive(on: DispatchQueue.main)
			.sink { [self] in updateWindowAppearance() }
			.store(in: &cancellables)

		Defaults.publisher(.muteAudio, options: [])
			.receive(on: DispatchQueue.main)
			.sink { [self] _ in
				if !showingMovie { recreateWebViewAndReload() }
			}
			.store(in: &cancellables)

		KeyboardShortcuts.onKeyUp(for: .toggleBrowsingMode) {
			if Defaults[.motionID] == nil { Defaults[.isBrowsingMode].toggle() }
		}

		KeyboardShortcuts.onKeyUp(for: .toggleEnabled) { [self] in
			isManuallyDisabled.toggle()
		}

		KeyboardShortcuts.onKeyUp(for: .reload) { [self] in
			reloadWebsite()
		}

		KeyboardShortcuts.onKeyUp(for: .nextWebsite) {
			WebsitesController.shared.makeNextCurrent()
		}

		KeyboardShortcuts.onKeyUp(for: .previousWebsite) {
			WebsitesController.shared.makePreviousCurrent()
		}

		KeyboardShortcuts.onKeyUp(for: .randomWebsite) {
			WebsitesController.shared.makeRandomCurrent()
		}
	}
}
