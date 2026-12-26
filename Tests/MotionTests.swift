import AVFoundation
import Cocoa

@main
struct MotionTests {
	@MainActor
	static func main() async throws {
		_ = NSApplication.shared
		let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
		try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
		defer { try? FileManager.default.removeItem(at: root) }
		let library = MotionLibrary(resources: URL(fileURLWithPath: "Motion"),
			imports: root.appendingPathComponent("copies"))
		precondition(library.all.map(\.id) == ["Fjord", "Orbit"])
		precondition(library.clip(id: "../Fjord") == nil)

		let invalid = root.appendingPathComponent("bad.mp4")
		try Data("no video".utf8).write(to: invalid)
		do {
			_ = try await library.add(invalid)
			fatalError("Accepted a corrupt file")
		} catch { precondition(library.all.count == 2) }
		let original = library.bundled[0]
		let copy = try await library.add(original.url)
		precondition(copy.imported && copy.url != original.url)
		precondition(library.all.contains(copy) && library.clip(id: copy.id) == copy)
		try library.remove(copy)
		try library.remove(original)
		precondition(library.clip(id: copy.id) == nil && library.all.count == 2)
		precondition(FileManager.default.fileExists(atPath: original.url.path))
		print("Import, lookup, rejection and removal passed.")

		let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 360),
			styleMask: .borderless, backing: .buffered, defer: false)
		let view = MotionView(frame: window.contentView!.bounds)
		window.contentView = view
		for clip in library.bundled {
			guard let poster = clip.poster, NSImage(contentsOf: poster) != nil else { fatalError("Missing poster") }
			let asset = AVURLAsset(url: clip.url)
			let duration = try await asset.load(.duration).seconds
			let audio = try await asset.loadTracks(withMediaType: .audio)
			let video = try await asset.loadTracks(withMediaType: .video)
			precondition(duration == 20 && audio.isEmpty && video.count == 1)
			view.play(clip.url)
			guard let layer = view.layer as? AVPlayerLayer, let player = layer.player as? AVQueuePlayer else {
				fatalError("No player")
			}
			precondition(layer.videoGravity == .resizeAspectFill)
			precondition(player.isMuted && !player.preventsDisplaySleepDuringVideoPlayback)
			for _ in 0..<100 {
				if player.currentTime().seconds > 0.2 { break }
				try await Task.sleep(for: .milliseconds(50))
			}
			guard let first = player.currentItem, player.currentTime().seconds > 0.2 else { fatalError("No playback") }
			view.play(clip.url)
			precondition(layer.player === player)
			await player.seek(to: CMTime(seconds: duration - 0.5, preferredTimescale: 600),
				toleranceBefore: .zero, toleranceAfter: .zero)
			for _ in 0..<100 {
				if let item = player.currentItem, item !== first, player.currentTime().seconds > 0.1 { break }
				try await Task.sleep(for: .milliseconds(50))
			}
			precondition(player.currentItem != nil && player.currentItem !== first && player.rate > 0)
			print("\(clip.title) advanced through a loop. Layer ready: \(layer.isReadyForDisplay)")
			view.stop()
			precondition(player.items().isEmpty && player.rate == 0 && layer.player == nil)
		}
	}
}
