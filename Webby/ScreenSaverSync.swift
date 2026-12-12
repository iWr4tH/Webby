import Cocoa
import Combine
import Defaults

/**
Keeps the screen saver settings edited in Webby in step with Webby.saver.

The app and the screen saver run in different sandboxes and can't read each other's preferences. They send the settings to each other as a JSON string in a distributed notification, and the newest revision wins on both sides:

- When the screen saver starts or its preview opens, it posts a request with its own settings. Webby adopts them if they are newer (for example, after a change in Options), or replies with its own.
- When settings change in Webby, Webby posts them so a running screen saver or preview reloads.

Keep the names and keys in step with `ScreenSaver/WebbyScreenSaverView.m`.
*/
@MainActor
final class ScreenSaverSync: ObservableObject {
	static let shared = ScreenSaverSync()

	private static let settingsName = Notification.Name("ca.iwr4th.Webby.ScreenSaver.settings")
	private static let requestName = Notification.Name("ca.iwr4th.Webby.ScreenSaver.request")

	struct Settings: Codable, Equatable {
		var revision: Double
		var website: String
		var span: Bool
		var displayWebsites: [String: String]
	}

	/// The last time the screen saver contacted Webby, shown in settings so people can tell the two are connected.
	@Published private(set) var lastContact: Date?

	private var cancellables = Set<AnyCancellable>()
	private var isStarted = false

	private init() {}

	func start() {
		guard !isStarted else {
			return
		}

		isStarted = true
		let center = DistributedNotificationCenter.default()

		center.publisher(for: Self.requestName)
			.map { $0.object as? String }
			.receive(on: DispatchQueue.main)
			.sink { [weak self] json in
				self?.receive(json, replyIfOlder: true)
			}
			.store(in: &cancellables)

		center.publisher(for: Self.settingsName)
			.map { $0.object as? String }
			.receive(on: DispatchQueue.main)
			.sink { [weak self] json in
				self?.receive(json, replyIfOlder: false)
			}
			.store(in: &cancellables)

		publish()
	}

	var current: Settings {
		Settings(
			revision: Defaults[.saverSettingsRevision],
			website: Defaults[.saverWebsite],
			span: Defaults[.saverSpan],
			displayWebsites: Defaults[.saverDisplayWebsites]
		)
	}

	func save(website: String, span: Bool, displayWebsites: [String: String]) {
		Defaults[.saverWebsite] = website
		Defaults[.saverSpan] = span
		Defaults[.saverDisplayWebsites] = displayWebsites
		Defaults[.saverSettingsRevision] = WebbyNextRevision(Defaults[.saverSettingsRevision], Date().timeIntervalSince1970)
		publish()
	}

	private func publish() {
		let settings = current
		guard
			settings.revision > 0,
			let data = try? JSONEncoder().encode(settings),
			let json = String(data: data, encoding: .utf8)
		else {
			return
		}

		DistributedNotificationCenter.default().postNotificationName(Self.settingsName, object: json, userInfo: nil, deliverImmediately: true)
	}

	private func receive(_ json: String?, replyIfOlder: Bool) {
		if replyIfOlder {
			lastContact = Date()
		}

		guard
			let data = json?.data(using: .utf8),
			let received = try? JSONDecoder().decode(Settings.self, from: data)
		else {
			if replyIfOlder {
				publish()
			}
			return
		}

		if received.revision > Defaults[.saverSettingsRevision] {
			Defaults[.saverWebsite] = received.website
			Defaults[.saverSpan] = received.span
			Defaults[.saverDisplayWebsites] = received.displayWebsites
			Defaults[.saverSettingsRevision] = received.revision
		} else if replyIfOlder, received.revision < Defaults[.saverSettingsRevision] {
			publish()
		}
	}
}
