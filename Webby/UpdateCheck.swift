import Foundation

enum WebbyUpdate: Equatable {
	case current
	case missingDownload
	case available(version: String, isPreview: Bool, url: URL)
}

enum WebbyUpdateCheck {
	private static let endpoint = URL(string: "https://api.github.com/repos/iWr4tH/Webby/releases?per_page=100")!
	private static let downloads = URL(string: "https://github.com/iWr4tH/Webby/releases/download")!

	private struct Release: Decodable {
		struct Asset: Decodable {
			let name: String
			let state: String
		}

		let tag_name: String
		let draft: Bool
		let prerelease: Bool
		let assets: [Asset]
	}

	static func fetch(installedVersion: String) async throws -> WebbyUpdate {
		var request = URLRequest(url: endpoint, timeoutInterval: 15)
		request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
		request.setValue("Webby", forHTTPHeaderField: "User-Agent")
		let (data, response) = try await URLSession.shared.data(for: request)
		guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
			throw URLError(.badServerResponse)
		}
		return try select(from: data, installedVersion: installedVersion)
	}

	static func select(from data: Data, installedVersion: String) throws -> WebbyUpdate {
		guard let installed = versionParts(installedVersion) else {
			throw URLError(.cannotParseResponse)
		}

		let releases = try JSONDecoder().decode([Release].self, from: data)
		var hasNewerVersion = false
		var bestVersion = installed
		var result: WebbyUpdate = .current
		for release in releases where !release.draft {
			guard let version = versionParts(release.tag_name), installed.lexicographicallyPrecedes(version) else {
				continue
			}
			hasNewerVersion = true
			let number = version.map(String.init).joined(separator: ".")
			let name = "Webby-\(number)-macOS.zip"
			guard bestVersion.lexicographicallyPrecedes(version),
				release.assets.contains(where: { $0.name == name && $0.state == "uploaded" }) else {
				continue
			}
			bestVersion = version
			result = .available(version: number, isPreview: release.prerelease,
				url: downloads.appending(path: release.tag_name).appending(path: name))
		}
		return result == .current && hasNewerVersion ? .missingDownload : result
	}

	private static func versionParts(_ value: String) -> [Int32]? {
		let number = value.hasPrefix("v") ? value.dropFirst() : value[...]
		let parts = number.split(separator: ".", omittingEmptySubsequences: false)
		guard parts.count == 3 else { return nil }
		var parsed: [Int32] = []
		for part in parts {
			guard !part.isEmpty, part.allSatisfy({ $0.isASCII && $0.isNumber }),
				let component = Int32(part), String(component) == part else {
				return nil
			}
			parsed.append(component)
		}
		return parsed
	}
}
