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
		precondition(abs(copy.importedAspect! - 16.0 / 9) < 0.01)
		precondition(copy.sources(for: .wide) == [copy.url])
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
		// Three simulated displays with one common canvas and one decoder.
		let panels = (0..<3).map { _ in
			NSWindow(contentRect: CGRect(x: 0, y: 0, width: 320, height: 180),
				styleMask: .borderless, backing: .buffered, defer: false)
		}
		defer { for panel in panels { panel.contentView = nil } }
		let slices = panels.enumerated().map { index, panel -> MotionView in
			let slice = MotionView(frame: CGRect(x: -320 * index, y: 0, width: 960, height: 180))
			panel.contentView!.addSubview(slice)
			return slice
		}
		let layers = slices.map { $0.layer as! AVPlayerLayer }
		for clip in library.bundled {
			for format in MotionFormat.allCases {
				let sources = clip.sources(for: format)
				precondition(sources.count == (format.fallback == nil ? 1 : 2))
				let asset = AVURLAsset(url: sources[0])
				let duration = try await asset.load(.duration)
				let audio = try await asset.loadTracks(withMediaType: .audio)
				let video = try await asset.loadTracks(withMediaType: .video)
				let size = try await video[0].load(.naturalSize)
				precondition(abs(duration.seconds - 20) < 0.01 && audio.isEmpty && MotionFormat.best(for: size) == format)
			}
			let sources = clip.sources(for: .wide)
			slices[0].play(sources: sources)
			for slice in slices.dropFirst() { slice.play(sources: sources, sharing: slices[0].playback) }
			for _ in 0..<150 {
				if layers.allSatisfy({ $0.isReadyForDisplay }) && (layers[0].player?.currentTime().seconds ?? 0) > 0.3 { break }
				try await Task.sleep(for: .milliseconds(50))
			}
			guard let shared = layers[0].player, layers.allSatisfy({ $0.isReadyForDisplay && $0.player === shared }) else {
				let diagnostics = layers.map { "ready \($0.isReadyForDisplay), time \($0.player?.currentTime().seconds ?? -1)" }
				fatalError("Not all slices are playing: \(slices[0].playback!.movie.lastPathComponent), \(diagnostics)")
			}
			print("Three layers ready for \(slices[0].playback!.movie.lastPathComponent), time \(shared.currentTime().seconds)")
			precondition(shared.currentTime().seconds > 0.25)
			slices[1].stop()
			precondition(shared.rate > 0 && layers[1].player == nil)
			slices[1].play(sources: sources, sharing: slices[0].playback)
			for _ in 0..<80 {
				if layers[1].isReadyForDisplay { break }
				try await Task.sleep(for: .milliseconds(50))
			}
			precondition(layers[1].player === shared && layers[1].isReadyForDisplay)
			for slice in slices { slice.stop() }
			precondition(shared.rate == 0)
		}

		let fallback = original.sources(for: .compact)[0]
		view.play(sources: [invalid, fallback])
		for _ in 0..<120 {
			if view.playback?.movie == fallback && (view.layer as? AVPlayerLayer)?.isReadyForDisplay == true { break }
			try await Task.sleep(for: .milliseconds(50))
		}
		precondition(view.playback?.movie == fallback && (view.layer as? AVPlayerLayer)?.isReadyForDisplay == true)
		view.stop()
		print("Shared panorama, reconnection, fallback and cleanup passed.")
	}
}
