import Foundation

/// Builds a prefilled GitHub “new issue” page. Webby only opens the page in the user’s browser.
/// Nothing is sent until the user reviews and submits the issue on GitHub.
enum WebbyProblemReport {
	static let newIssue = "https://github.com/iWr4tH/Webby/issues/new"
	static let title = "Problem report"

	/// Keep this text identical to `ProblemReport.Body` in the Windows edition.
	static func body(appVersion: String, system: String) -> String {
		"""
		**Describe the problem**



		**Info**

		- Webby version: \(appVersion)
		- Operating system: \(system)

		<!-- Remove personal information and private website addresses before you submit. -->
		"""
	}

	static func url(appVersion: String, system: String) -> URL {
		let query = [
			("labels", "bug"),
			("title", title),
			("body", body(appVersion: appVersion, system: system))
		]
		.map { "\($0)=\(encode($1))" }
		.joined(separator: "&")
		return URL(string: "\(newIssue)?\(query)")!
	}

	/// Percent-encodes everything except unreserved characters, so “+”, “&” and “#” survive.
	static func encode(_ value: String) -> String {
		var allowed = CharacterSet()
		allowed.insert(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
		return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
	}

	/// For example, “macOS 15.2.0 (Apple silicon)”.
	static var currentSystem: String {
		let version = ProcessInfo.processInfo.operatingSystemVersion
		var isTranslated: Int32 = 0
		var size = MemoryLayout<Int32>.size
		let appleSilicon = isAppleSilicon
			|| (sysctlbyname("sysctl.proc_translated", &isTranslated, &size, nil, 0) == 0 && isTranslated == 1)
		return "macOS \(version.majorVersion).\(version.minorVersion).\(version.patchVersion) (\(appleSilicon ? "Apple silicon" : "Intel"))"
	}

	private static var isAppleSilicon: Bool {
		#if arch(arm64)
		true
		#else
		false
		#endif
	}

	static var currentAppVersion: String {
		let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown"
		return "\(version) (macOS)"
	}

	static var currentURL: URL {
		url(appVersion: currentAppVersion, system: currentSystem)
	}
}
