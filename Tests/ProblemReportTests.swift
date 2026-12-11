import Foundation

@main
struct ProblemReportTests {
	static func main() {
		let url = WebbyProblemReport.url(appVersion: "0.3.1 (macOS)", system: "macOS 15.2.0 (Apple silicon)")
		let components = URLComponents(url: url, resolvingAgainstBaseURL: false)!
		precondition(components.scheme == "https" && components.host == "github.com" && components.path == "/iWr4tH/Webby/issues/new")
		let items = Dictionary(uniqueKeysWithValues: components.queryItems!.map { ($0.name, $0.value ?? "") })
		precondition(items["title"] == "Problem report")
		precondition(items["labels"] == "bug")
		let body = items["body"]!
		precondition(body.hasPrefix("**Describe the problem**\n\n\n\n**Info**"), "The description starts empty.")
		precondition(body.contains("- Webby version: 0.3.1 (macOS)\n- Operating system: macOS 15.2.0 (Apple silicon)\n"))

		precondition(WebbyProblemReport.encode("a+b&c=d#e f\n") == "a%2Bb%26c%3Dd%23e%20f%0A", "Reserved characters are encoded.")
		precondition(!url.absoluteString.contains(" ") && !url.absoluteString.contains("\n"))
		precondition(WebbyProblemReport.currentSystem.hasPrefix("macOS "))
		print("Problem report tests passed.")
	}
}
