import AVFoundation
import Cocoa

// Exercise the real AppKit notification path without depending on which other
// apps or Spaces happen to cover a test window.
private final class SimulatedWindow: NSWindow {
	var exposed = true {
		didSet {
			NotificationCenter.default.post(name: NSWindow.didChangeOcclusionStateNotification, object: self)
		}
	}

	override var occlusionState: NSWindow.OcclusionState { exposed ? [.visible] : [] }
}

@main
struct MotionTests {
	@MainActor
	static func main() async throws {
		let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
		let library = MotionLibrary(resources: URL(fileURLWithPath: "Motion"),
			imports: root.appendingPathComponent("copies"))
		MotionCatalogTests.verify(library)
		try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
		defer { try? FileManager.default.removeItem(at: root) }
		let installed = library.bundled
		precondition(library.all == installed)
		precondition(library.clip(id: "../Fjord") == nil)
		_ = NSApplication.shared

		let invalid = root.appendingPathComponent("bad.mp4")
		try Data("no video".utf8).write(to: invalid)
		do {
			_ = try await library.add(invalid)
			fatalError("Accepted a corrupt file")
		} catch { precondition(library.all.count == installed.count) }
		let original = library.bundled[0]
		let cancelled = Task { try await library.add(original.url) }
		cancelled.cancel()
		do {
			_ = try await cancelled.value
			fatalError("Import continued after cancellation")
		} catch is CancellationError {
			let leftovers = try FileManager.default.contentsOfDirectory(atPath: library.imports.path)
			precondition(leftovers.isEmpty)
		}
		let copy = try await library.add(original.url)
		precondition(copy.poster.flatMap { NSImage(contentsOf: $0) } != nil)
		precondition(copy.imported && copy.url != original.url)
		precondition(abs(copy.importedAspect! - 16.0 / 9) < 0.01)
		precondition(copy.sources(for: .wide) == [copy.url])
		precondition(library.all.contains(copy) && library.clip(id: copy.id) == copy)
		try library.remove(copy)
		try library.remove(original)
		precondition(library.clip(id: copy.id) == nil && library.all.count == installed.count)
		precondition(FileManager.default.fileExists(atPath: original.url.path))
		print("Import, lookup, rejection and removal passed.")

		let window = SimulatedWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 360),
			styleMask: .borderless, backing: .buffered, defer: false)
		let view = MotionView(frame: window.contentView!.bounds)
		window.contentView = view
		for clip in library.bundled {
			guard let poster = clip.poster, NSImage(contentsOf: poster) != nil else { fatalError("Missing poster") }
			let compact = library.resources.appendingPathComponent(clip.id + "Compact.jpg")
			precondition(NSImage(contentsOf: compact) != nil)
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
			precondition(view.layer === layer && layer.player === player)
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
			let replacement = view.layer as! AVPlayerLayer
			precondition(replacement !== layer && replacement.player == nil && replacement.videoGravity == .resizeAspectFill)
			view.stop()
			precondition(view.layer === replacement)
		}
		// Three simulated displays with one common canvas and one decoder.
		let panels = (0..<3).map { _ in
			SimulatedWindow(contentRect: CGRect(x: 0, y: 0, width: 320, height: 180),
				styleMask: .borderless, backing: .buffered, defer: false)
		}
		defer { for panel in panels { panel.contentView = nil } }
		let slices = panels.enumerated().map { index, panel -> MotionView in
			let slice = MotionView(frame: CGRect(x: -320 * index, y: 0, width: 960, height: 180))
			panel.contentView!.addSubview(slice)
			return slice
		}
		var layers: [AVPlayerLayer] { slices.map { $0.layer as! AVPlayerLayer } }
		func stopSlices() {
			let old = layers
			let frames = old.map(\.frame)
			for slice in slices { slice.stop() }
			for (index, layer) in layers.enumerated() {
				precondition(old[index].player == nil && layer !== old[index] && layer.player == nil)
				precondition(layer.frame == frames[index] && layer.videoGravity == .resizeAspectFill)
			}
		}
		for clip in library.bundled {
			for format in MotionFormat.allCases {
				let sources = clip.sources(for: format)
				precondition(sources.count == (format.fallback == nil ? 1 : 2))
				let asset = AVURLAsset(url: sources[0])
				let duration = try await asset.load(.duration)
				let audio = try await asset.loadTracks(withMediaType: .audio)
				let video = try await asset.loadTracks(withMediaType: .video)
				let size = try await video[0].load(.naturalSize)
				let rate = try await video[0].load(.nominalFrameRate)
				precondition(rate == 24 && video.count == 1)
				let sizes: [MotionFormat: CGSize] = [
					.hd: CGSize(width: 1920, height: 1080), .qhd: CGSize(width: 2560, height: 1440),
					.uhd: CGSize(width: 3840, height: 2160), .compact: CGSize(width: 3840, height: 900),
					.panorama: CGSize(width: 6400, height: 1500), .wide: CGSize(width: 7680, height: 1800)
				]
				precondition(size == sizes[format])
				if let fallback = format.fallback {
					precondition(sources.last == clip.sources(for: fallback).first)
					precondition(clip.previewSources(for: size).first == sources.last)
				}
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
			if clip.id == "Orbit" {
				let originalPolicy = NSApp.activationPolicy()
				for policy in [NSApplication.ActivationPolicy.regular, .accessory, .regular] {
					let position = shared.currentTime().seconds
					let item = shared.currentItem
					precondition(NSApp.setActivationPolicy(policy))
					try await Task.sleep(for: .milliseconds(300))
					precondition(NSApp.activationPolicy() == policy)
					precondition(layers.allSatisfy { $0.player === shared })
					precondition(shared.currentItem === item && shared.currentTime().seconds > position)
				}
				_ = NSApp.setActivationPolicy(originalPolicy)
				print("Orbital Dawn continued on one player across Dock visibility changes.")
			}
			// A brief cover must not tear down layers. Leave two panes
			// covered through the grace period, then rejoin a running queue.
			for panel in panels.prefix(2) { panel.exposed = false }
			try await Task.sleep(for: .milliseconds(300))
			precondition(layers.allSatisfy { $0.player === shared })
			panels[1].exposed = true
			let before = shared.currentTime().seconds
			for _ in 0..<80 {
				if layers[0].player == nil { break }
				try await Task.sleep(for: .milliseconds(50))
			}
			precondition(layers[0].player == nil && shared.rate > 0)
			precondition(layers.dropFirst().allSatisfy { $0.player === shared && $0.isReadyForDisplay })
			precondition(shared.currentTime().seconds > before + 1)
			panels[0].exposed = true
			precondition(layers[0].player === shared)
			for _ in 0..<50 {
				if layers[0].isReadyForDisplay { break }
				try await Task.sleep(for: .milliseconds(20))
			}
			precondition(layers.allSatisfy { $0.player === shared && $0.isReadyForDisplay })
			for panel in panels.prefix(2) { panel.exposed = false }
			for _ in 0..<80 {
				if layers.prefix(2).allSatisfy({ $0.player == nil }) { break }
				try await Task.sleep(for: .milliseconds(50))
			}
			precondition(layers.prefix(2).allSatisfy { $0.player == nil })
			precondition(layers[2].player === shared && shared.rate > 0 && layers[2].isReadyForDisplay)
			panels[2].exposed = false
			try await Task.sleep(for: .milliseconds(450))
			let paused = shared.currentTime().seconds
			guard shared.rate == 0 else { fatalError("All three panes are covered but playback continued") }
			try await Task.sleep(for: .milliseconds(250))
			precondition(abs(shared.currentTime().seconds - paused) < 0.02)
			precondition(layers.prefix(2).allSatisfy { $0.player == nil })
			panels[0].exposed = true
			try await Task.sleep(for: .milliseconds(300))
			precondition(layers[0].player === shared && layers[0].isReadyForDisplay)
			precondition(layers[1].player == nil)
			precondition(shared.rate > 0 && shared.currentTime().seconds > paused + 0.06)
			for panel in panels { panel.exposed = true }
			precondition(layers.allSatisfy { $0.player === shared })
			let detached = layers[1]
			slices[1].stop()
			precondition(shared.rate > 0 && detached.player == nil && layers[1] !== detached && layers[1].player == nil)
			slices[1].play(sources: sources, sharing: slices[0].playback)
			for _ in 0..<80 {
				if layers[1].isReadyForDisplay { break }
				try await Task.sleep(for: .milliseconds(50))
			}
			precondition(detached.player == nil && layers[1].player === shared && layers[1].isReadyForDisplay)
			stopSlices()
			precondition(shared.rate == 0)
		}

		// A running clock alone doesn't prove every slice received a frame.
		let scenes = library.bundled
		for index in 0..<12 {
			let clip = scenes[index % scenes.count]
			let sources = clip.sources(for: index % 4 < 2 ? .panorama : .wide)
			slices[0].play(sources: sources)
			for slice in slices.dropFirst() { slice.play(sources: sources, sharing: slices[0].playback) }
			try await Task.sleep(for: .milliseconds(650))
			for _ in 0..<40 {
				if layers.allSatisfy({ $0.isReadyForDisplay }) { break }
				try await Task.sleep(for: .milliseconds(50))
			}
			guard let shared = layers[0].player, shared.currentTime().seconds > 0.25,
				layers.allSatisfy({ $0.player === shared && $0.isReadyForDisplay }) else {
				fatalError("Switch \(index + 1), \(clip.title): readiness \(layers.map(\.isReadyForDisplay))")
			}
			stopSlices()
			precondition(shared.rate == 0)
		}
		print("All three layers ready through 12 rapid panorama selections.")

		// Repeat groups use the entire ordered source list, including the fallback.
		let standard = original.sources(for: .hd)
		let high = original.sources(for: .uhd)
		var group = MotionPlaybackGroup()
		for (slice, list) in zip(slices, [standard, high, standard]) {
			slice.play(sources: list, sharing: group.playback(for: list))
		}
		let repeated = layers[0].player!
		precondition(repeated === layers[2].player && repeated !== layers[1].player)
		precondition(group.playback(for: [high[0]]) !== slices[1].playback)
		panels[1].exposed = false
		try await Task.sleep(for: .milliseconds(450))
		precondition(repeated.rate > 0 && layers[1].player?.rate == 0)
		panels[1].exposed = true
		panels[2].exposed = false
		slices[0].stop()
		try await Task.sleep(for: .milliseconds(450))
		precondition(layers[2].player === repeated && repeated.rate == 0)
		panels[2].exposed = true
		precondition(repeated.rate > 0)
		var reconnect = MotionPlaybackGroup()
		let survivor = reconnect.playback(for: standard, reusing: slices[2].playback)
		slices[0].play(sources: standard, sharing: reconnect.playback(for: standard))
		precondition(layers[0].player === repeated)
		stopSlices()
		precondition(repeated.rate == 0 && repeated.currentItem == nil)
		slices[0].play(sources: standard, sharing: survivor)
		precondition(layers[0].player != nil && layers[0].player !== repeated)
		slices[0].stop()

		let row = (0..<3).map { MotionDisplay(frame: CGRect(x: 1920 * $0, y: 0, width: 1920, height: 1080)) }
		let span = MotionPreviewPlan(row, requested: .automatic, aspect: nil, oneDisplay: false)
		let preview = MotionPreviewRequest(clip: original, plan: span)
		let choices = try await preview.validatedSources()
		let fallback = original.sources(for: .compact)[0]
		precondition(choices.first?.first == fallback)
		let broken = MotionClip(id: "Broken", title: "Test", url: invalid, poster: nil)
		try FileManager.default.copyItem(at: invalid, to: root.appendingPathComponent("BrokenCompact.mp4"))
		try FileManager.default.copyItem(at: fallback, to: root.appendingPathComponent("BrokenWide.mp4"))
		let recovered = try await MotionPreviewRequest(clip: broken, plan: span).validatedSources()
		precondition(recovered.first?.first?.lastPathComponent == "BrokenWide.mp4")

		var reported = false
		view.play(invalid)
		view.playback?.onFailure = { reported = true }
		for _ in 0..<120 {
			if reported { break }
			try await Task.sleep(for: .milliseconds(50))
		}
		precondition(reported && view.playback?.failed == true)
		view.stop()
		window.exposed = false
		view.play(sources: [invalid, fallback])
		for _ in 0..<120 {
			if view.playback?.movie == fallback && (view.layer as? AVPlayerLayer)?.isReadyForDisplay == true { break }
			try await Task.sleep(for: .milliseconds(50))
		}
		precondition(view.playback?.movie == fallback && (view.layer as? AVPlayerLayer)?.isReadyForDisplay == true)
		let covered = (view.layer as! AVPlayerLayer).player!
		precondition(covered.rate == 0)
		window.exposed = true
		precondition(covered.rate > 0)
		let workspace = NSWorkspace.shared.notificationCenter
		workspace.post(name: NSWorkspace.screensDidSleepNotification, object: nil)
		precondition(covered.rate == 0)
		window.contentView = nil
		window.exposed = false
		workspace.post(name: NSWorkspace.screensDidWakeNotification, object: nil)
		window.contentView = view
		precondition(covered.rate == 0)
		window.exposed = true
		precondition(covered.rate > 0)
		view.stop()
		print("Occlusion, resume, hidden fallback, sleep and wake passed.")
		print("Shared panorama, reconnection, fallback and cleanup passed.")
	}
}
