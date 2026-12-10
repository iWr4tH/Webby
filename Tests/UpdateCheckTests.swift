import Foundation

@main
struct UpdateCheckTests {
	static func main() throws {
		let releases = Data("""
		[
		  {"tag_name":"v1.0.0","draft":false,"prerelease":false,"assets":[{"name":"Webby-1.0.0-Windows-x64.zip","state":"uploaded"}]},
		  {"tag_name":"v0.3.0","draft":false,"prerelease":true,"assets":[{"name":"Webby-0.3.0-macOS.zip","state":"uploaded","browser_download_url":"https://example.org/untrusted"}]},
		  {"tag_name":"v0.10.0","draft":false,"prerelease":true,"assets":[{"name":"Webby-0.10.0-macOS.zip","state":"new"}]},
		  {"tag_name":"v0.9.0","draft":true,"prerelease":false,"assets":[{"name":"Webby-0.9.0-macOS.zip","state":"uploaded"}]},
		  {"tag_name":"v0.2.0","draft":false,"prerelease":false,"assets":[{"name":"Webby-0.2.0-macOS.zip","state":"uploaded"}]},
		  {"tag_name":"v99999999999.0.0","draft":false,"prerelease":false,"assets":[{"name":"Webby-99999999999.0.0-macOS.zip","state":"uploaded"}]}
		]
		""".utf8)

		let available = try WebbyUpdateCheck.select(from: releases, installedVersion: "0.2.0")
		assert(available == .available(version: "0.3.0", isPreview: true,
			url: URL(string: "https://github.com/iWr4tH/Webby/releases/download/v0.3.0/Webby-0.3.0-macOS.zip")!))
		let missing = try WebbyUpdateCheck.select(from: releases, installedVersion: "0.3.0")
		assert(missing == .missingDownload)
		let current = try WebbyUpdateCheck.select(from: releases, installedVersion: "1.0.0")
		assert(current == .current)
		let numericOrder = Data("""
		[
		  {"tag_name":"v0.9.0","draft":false,"prerelease":false,"assets":[{"name":"Webby-0.9.0-macOS.zip","state":"uploaded"}]},
		  {"tag_name":"v0.10.0","draft":false,"prerelease":false,"assets":[{"name":"Webby-0.10.0-macOS.zip","state":"uploaded"}]}
		]
		""".utf8)
		let newer = try WebbyUpdateCheck.select(from: numericOrder, installedVersion: "0.3.0")
		assert(newer == .available(version: "0.10.0", isPreview: false,
			url: URL(string: "https://github.com/iWr4tH/Webby/releases/download/v0.10.0/Webby-0.10.0-macOS.zip")!))
		print("Mac update selection tests passed.")
	}
}
