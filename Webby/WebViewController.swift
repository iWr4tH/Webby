import Cocoa
@preconcurrency import Combine
import WebKit

@MainActor
final class WebViewController: NSObject, ObservableObject {
	@Published private(set) var health = "No website"
	private var retry: Task<Void, Never>?
	private var attempt = 0

	private func cancelRetry() {
		retry?.cancel()
		retry = nil
	}

	func reloadWallpaper() {
		if let requestedURL { loadURL(requestedURL) }
	}

	private func failed(_ error: Error?, status: Int = 0) {
		guard let url = requestedURL, url.scheme == "https" || url.scheme == "http",
			WebbyCanRetry(error as NSError?, status), AppState.shared.isEnabled, !AppState.shared.isBrowsingMode else {
			health = "Failed"
			return
		}
		cancelRetry()
		let seconds = WebbyRetrySeconds(attempt)
		attempt += 1
		health = "Retrying in \(seconds)s"
		retry = Task { [weak self] in
			try? await Task.sleep(for: .seconds(seconds))
			guard !Task.isCancelled, let self, requestedURL == url, loadedWebView != nil,
				AppState.shared.isEnabled, !AppState.shared.showingMovie else { return }
			guard !AppState.shared.isBrowsingMode else {
				health = "Failed"
				return
			}
			loadURL(url, retrying: true)
		}
	}

	private var popupWindow: NSWindow?
	private let popupViews = NSHashTable<WKWebView>.weakObjects()
	private let didLoadSubject = PassthroughSubject<Result<Void, Error>, Never>()
	private var currentDownloadFile: URL?

	/**
	Publishes when the web view finishes loading a page.
	*/
	lazy var didLoadPublisher = didLoadSubject.eraseToAnyPublisher()

	private var response: HTTPURLResponse?
	private(set) var requestedURL: URL?
	var wallpaperLayout = WallpaperLayout.normal
	var website: Website?
	var isSecondary = false

	private func createWebView() -> SSWebView {
		let configuration = WKWebViewConfiguration()
		configuration.allowsAirPlayForMediaPlayback = false
		configuration.applicationNameForUserAgent = "\(SSApp.name)/\(SSApp.version)"

		// TODO: Enable this again when https://github.com/sindresorhus/Plash/issues/9 is fixed.
//		configuration.suppressesIncrementalRendering = true

		let userContentController = WKUserContentController()
		configuration.userContentController = userContentController

		if Defaults[.muteAudio] || isSecondary {
			userContentController.muteAudio()
		}

		let preferences = WKPreferences()
		preferences.javaScriptCanOpenWindowsAutomatically = false
		preferences.isDeveloperExtrasEnabled = true
		preferences.isElementFullscreenEnabled = true
		configuration.preferences = preferences

		let webView = SSWebView(frame: .zero, configuration: configuration)
		webView.website = website
		webView.navigationDelegate = self
		webView.uiDelegate = self
		webView.allowsBackForwardNavigationGestures = true
		webView.allowsMagnification = true
		webView.customUserAgent = SSWebView.safariUserAgent
		webView.drawsBackground = false

		userContentController.addJavaScript("document.documentElement.classList.add('is-webby-app', 'is-plash-app')")

		if let website {
			if website.invertColors2 != .never {
				userContentController.invertColors(
					onlyWhenInDarkMode: website.invertColors2 == .darkMode
				)
			}

			if website.usePrintStyles {
				webView.mediaType = "print"
			}

			if !website.css.trimmed.isEmpty {
				userContentController.addCSS(website.css)
			}

			if !website.javaScript.trimmed.isEmpty {
				userContentController.addJavaScript(
					"""
					try {
						\(website.javaScript)
					} catch (error) {
						alert(`Custom JavaScript threw an error:\n\n${error}`);
						throw error;
					}
					"""
				)
			}

			// Google Sheets shows an error message when we use the Safari or Chrome user agent.
			if website.url.hasDomain("google.com") {
				webView.customUserAgent = ""
			}
		}

		return webView
	}

	// DesktopWindow owns the displayed browser. Reading status or receiving a
	// late delegate callback must never create one, especially during playback.
	private(set) weak var loadedWebView: SSWebView?

	var webView: SSWebView {
		if let loadedWebView { return loadedWebView }
		let browser = createWebView()
		loadedWebView = browser
		return browser
	}

	func discardWebView() {
		guard loadedWebView != nil || website != nil || requestedURL != nil else { return }
		cancelRetry()
		let browser = loadedWebView
		loadedWebView = nil
		requestedURL = nil
		response = nil
		attempt = 0
		website = nil
		health = "No website"
		browser?.navigationDelegate = nil
		browser?.uiDelegate = nil
		browser?.stopLoading()
		browser?.removeFromSuperview()
		for popup in popupViews.allObjects {
			popup.navigationDelegate = nil
			popup.uiDelegate = nil
			popup.stopLoading()
			popup.window?.close()
		}
		popupViews.removeAllObjects()
		popupWindow = nil
	}

	private func owns(_ browser: WKWebView) -> Bool {
		guard let loadedWebView, AppState.shared.isEnabled, !AppState.shared.showingMovie else { return false }
		return browser === loadedWebView || popupViews.contains(browser)
	}

	func reloadCurrentPage() {
		loadedWebView?.reload()
	}

	func reloadCurrentPageFromOrigin() {
		loadedWebView?.reloadFromOrigin()
	}

	// TODO: When Swift 6 is out, make this async and throw instead of using `onLoaded` handler.
	func loadURL(_ url: URL, retrying: Bool = false) {
		guard let webView = loadedWebView, owns(webView) else { return }
		cancelRetry()
		if !retrying { attempt = 0 }
		health = website == nil ? "No website" : "Loading…"
		requestedURL = url
		response = nil
		guard !url.isFileURL else {
			_ = url.accessSandboxedURLByPromptingIfNeeded()
			webView.loadFileURL(url.appendingPathComponent("index.html", isDirectory: false), allowingReadAccessTo: url)

			return
		}

		var request = URLRequest(url: url)
		request.cachePolicy = .reloadIgnoringLocalCacheData
		webView.load(request)
	}

	private func internalOnLoaded(_ error: Error?) {
		// TODO: A minor improvement would be to inject this on `DOMContentLoaded` using `WKScriptMessageHandler`.
		loadedWebView?.toggleBrowsingModeClass()

		if let error {
			guard !WKWebView.canIgnoreError(error) else {
				didLoadSubject.send(.success(()))
				return
			}

			failed(error)
			didLoadSubject.send(.failure(error))
			return
		}

		didLoadSubject.send(.success(()))
	}
}

extension WebViewController: WKNavigationDelegate {
	func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
		guard owns(webView) else { return .cancel }
		if
			Defaults[.openExternalLinksInBrowser],
			navigationAction.navigationType == .linkActivated,
			let originalURL = webView.url,
			let newURL = navigationAction.request.url,
			originalURL.host != newURL.host
		{
			// Hide Plash if it's in front of everything.
			if Defaults[.isBrowsingMode], Defaults[.bringBrowsingModeToFront] {
				Defaults[.isBrowsingMode] = false
			}

			newURL.open()

			return .cancel
		}

		if navigationAction.shouldPerformDownload {
			return .download
		}

		// Fix signing into Google Account. Google has some stupid protection against fake user agents for "accounts.google.com" and "docs.google.com".
		if let host = navigationAction.request.url?.host {
			let useBlankUserAgent = host == "google.com" || host.hasSuffix(".google.com")
			webView.customUserAgent = useBlankUserAgent ? "" : SSWebView.safariUserAgent
		}

		return .allow
	}

	func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse) async -> WKNavigationResponsePolicy {
		guard owns(webView) else { return .cancel }
		if
			webView === loadedWebView,
			navigationResponse.isForMainFrame,
			let response = navigationResponse.response as? HTTPURLResponse
		{
			self.response = response
		}

		return navigationResponse.canShowMIMEType ? .allow : .download
	}

	func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
		guard webView === loadedWebView, owns(webView) else { return }
		cancelRetry()
		response = nil
		if website != nil { health = "Loading…" }
	}

	func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
		guard webView === loadedWebView, owns(webView) else { return }
		if let status = response?.statusCode, status >= 400 {
			failed(nil, status: status)
			return
		}
		cancelRetry()
		attempt = 0
		health = website == nil ? "No website" : "Loaded"
		webView.applyStandaloneImageLayout(wallpaperLayout, mimeType: response?.mimeType)

		if let zoom = loadedWebView?.zoomLevelDefaultsValue {
			webView.pageZoom = zoom
		}

		internalOnLoaded(nil)
	}

	func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
		guard webView === loadedWebView, owns(webView) else { return }
		internalOnLoaded(error)
	}

	func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
		guard webView === loadedWebView, owns(webView) else { return }
		internalOnLoaded(error)
	}

	func webView(_ webView: WKWebView, respondTo challenge: URLAuthenticationChallenge) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
		guard owns(webView) else { return (.cancelAuthenticationChallenge, nil) }
		// We're intentionally allowing this in non-browsing mode as loading the URL would fail otherwise.
		let result = await webView.defaultAuthChallengeHandler(
			challenge: challenge,
			allowSelfSignedCertificate: website?.allowSelfSignedCertificate ?? false
		)
		guard owns(webView) else { return (.cancelAuthenticationChallenge, nil) }
		return result
	}

	func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
		guard owns(webView) else { return }
		download.delegate = self
	}

	func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
		guard owns(webView) else { return }
		download.delegate = self
	}
}

extension WebViewController: WKUIDelegate {
	/**
	Private `WKUIDelegate` method. WebKit denies pointer lock requests unless the delegate implements this and grants them.
	*/
	@objc(_webViewDidRequestPointerLock:completionHandler:)
	func webViewDidRequestPointerLock(_ webView: WKWebView, completionHandler: @escaping (Bool) -> Void) {
		completionHandler(owns(webView) && AppState.shared.isBrowsingMode && Defaults[.allowPointerLock])
	}

	func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
		guard owns(webView) else { return nil }
		guard
			AppState.shared.isBrowsingMode,
			NSEvent.modifiers != .option
		else {
			// This makes it so that requests to open something in a new window just opens in the existing web view.
			if navigationAction.targetFrame == nil {
				webView.load(navigationAction.request)
			}

			return nil
		}

		let webView = WKWebView(frame: .zero, configuration: configuration)
		webView.navigationDelegate = self
		webView.uiDelegate = self
		webView.customUserAgent = WKWebView.safariUserAgent

		var styleMask: NSWindow.StyleMask = [
			.titled,
			.closable,
			.resizable
		]

		// We default the window to be resizable to make it user-friendly.
		if windowFeatures.allowsResizing?.boolValue == false {
			styleMask.remove(.resizable)
		}

		let window = NSWindow(
			contentRect: CGRect(origin: .zero, size: windowFeatures.size),
			styleMask: styleMask,
			backing: .buffered,
			defer: false
		)
		window.isReleasedWhenClosed = false // Since we manually release it.
		window.contentView = webView
		popupViews.add(webView)
		loadedWebView?.window?.addChildWindow(window, ordered: .above)
		window.center()
		window.makeKeyAndOrderFront(self)
		popupWindow = window

		webView.bind(\.title, to: window, at: \.title, default: "")
			.store(forTheLifetimeOf: webView)

		return webView
	}


	func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo) async -> Bool {
		guard owns(webView), AppState.shared.isBrowsingMode else {
			return false
		}

		return await webView.defaultConfirmHandler(message: message)
	}

	func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?, initiatedByFrame frame: WKFrameInfo) async -> String? {
		guard owns(webView), AppState.shared.isBrowsingMode else {
			return nil
		}

		return await webView.defaultPromptHandler(prompt: prompt, defaultText: defaultText)
	}

	// swiftlint:disable:next discouraged_optional_collection
	func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters, initiatedByFrame frame: WKFrameInfo) async -> [URL]? {
		guard owns(webView), AppState.shared.isBrowsingMode else {
			return nil
		}

		return await webView.defaultUploadPanelHandler(parameters: parameters)
	}

	func webViewDidClose(_ webView: WKWebView) {
		guard popupViews.contains(webView) else { return }
		popupViews.remove(webView)
		let window = webView.window
		window?.close()
		if window === popupWindow { popupWindow = nil }
	}
}

extension WebViewController: WKDownloadDelegate {
	func download(_ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String) async -> URL? {
		let url = URL.downloadsDirectory.appendingPathComponent(suggestedFilename).incrementalFilename()
		currentDownloadFile = url
		return url
	}

	func downloadDidFinish(_ download: WKDownload) {
		guard let currentDownloadFile else {
			return
		}

		NSWorkspace.shared.bounceDownloadsFolderInDock(for: currentDownloadFile)
	}

	func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
		error.presentAsModal()
	}
}
