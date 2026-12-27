import SwiftUI
import AVFoundation
import UniformTypeIdentifiers

/// One group per layout pass. The views own playback between passes.
@MainActor
struct MotionPlaybackGroup {
	private var players = [[URL]: MotionPlayback]()

	mutating func playback(for sources: [URL], reusing existing: MotionPlayback? = nil) -> MotionPlayback {
		if let player = players[sources] { return player }
		let player: MotionPlayback
		if let existing, existing.sources == sources, !existing.failed {
			player = existing
		} else {
			player = MotionPlayback(sources)
		}
		players[sources] = player
		return player
	}
}

@MainActor
final class MotionPlayback {
	let sources: [URL]
	private(set) var movie: URL
	private var queue: AVQueuePlayer?
	private var looper: AVPlayerLooper?
	private var status: NSKeyValueObservation?
	private var itemStatus: NSKeyValueObservation?
	private let layers = NSHashTable<AVPlayerLayer>.weakObjects()
	private let visibleLayers = NSHashTable<AVPlayerLayer>.weakObjects()
	private var playing = false
	private var disconnectTask: Task<Void, Never>?
	var onFailure: (() -> Void)?
	private(set) var failed = false

	init(_ sources: [URL]) {
		self.sources = sources
		movie = sources[0]
	}

	private func start() {
		let queue = AVQueuePlayer()
		self.queue = queue
		failed = false
		queue.isMuted = true
		queue.preventsDisplaySleepDuringVideoPlayback = false
		queue.allowsExternalPlayback = false
		looper = AVPlayerLooper(player: queue, templateItem: AVPlayerItem(url: movie))
		for layer in layers.allObjects { layer.player = queue }
		status = looper?.observe(\.status, options: [.initial, .new]) { [weak self, weak queue] loop, _ in
			if loop.status == .failed { Task { @MainActor in self?.fallBack(from: queue) } }
		}
		itemStatus = queue.observe(\.currentItem?.status, options: [.initial, .new]) { [weak self, weak queue] player, _ in
			if player.currentItem?.status == .failed { Task { @MainActor in self?.fallBack(from: queue) } }
		}
		updatePlayback()
	}

	// A panorama can have one layer per display, and matching Repeat sources
	// can share a queue. An occluded slice must never pause a visible sibling.
	private func updatePlayback() {
		guard let queue else { return }
		let needed = !visibleLayers.allObjects.isEmpty
		if needed != playing {
			playing = needed
			if needed { queue.play() } else { queue.pause() }
		}
		updateConnections(to: queue, playing: needed)
	}

	// AVPlayer still delivers frames to covered layers while a sibling plays.
	// Give short window transitions time to finish. When the last slice
	// pauses, leave disconnected outputs alone until they become visible.
	private func updateConnections(to queue: AVQueuePlayer, playing: Bool) {
		disconnectTask?.cancel()
		disconnectTask = nil
		guard playing else { return }
		var hasCoveredOutput = false
		for layer in layers.allObjects {
			if visibleLayers.contains(layer) {
				if layer.player == nil { layer.player = queue }
			} else if layer.player != nil {
				hasCoveredOutput = true
			}
		}
		guard hasCoveredOutput else { return }
		disconnectTask = Task { [weak self] in
			do { try await Task.sleep(for: .seconds(2)) } catch { return }
			guard let self, !Task.isCancelled else { return }
			for layer in layers.allObjects where !visibleLayers.contains(layer) {
				layer.player = nil
			}
			disconnectTask = nil
		}
	}

	private func fallBack(from sender: AVQueuePlayer?) {
		// Both observers can report the same failure after a switch or detach.
		guard let sender, sender === queue, !layers.allObjects.isEmpty else { return }
		stop()
		guard movie == sources.first, sources.count > 1 else {
			failed = true
			onFailure?()
			return
		}
		movie = sources[1]
		start()
	}

	func attach(_ layer: AVPlayerLayer, visible: Bool) {
		layers.add(layer)
		if visible { visibleLayers.add(layer) }
		if let queue {
			layer.player = queue
			updatePlayback()
		} else {
			start()
		}
	}

	func setVisible(_ visible: Bool, for layer: AVPlayerLayer) {
		guard layers.contains(layer), visibleLayers.contains(layer) != visible else { return }
		if visible { visibleLayers.add(layer) } else { visibleLayers.remove(layer) }
		updatePlayback()
	}

	func detach(_ layer: AVPlayerLayer) {
		layer.player = nil
		layers.remove(layer)
		visibleLayers.remove(layer)
		if layers.allObjects.isEmpty { stop() } else { updatePlayback() }
	}

	private func stop() {
		disconnectTask?.cancel()
		disconnectTask = nil
		status = nil
		itemStatus = nil
		playing = false
		queue?.pause()
		looper?.disableLooping()
		looper = nil
		queue?.removeAllItems()
		for layer in layers.allObjects { layer.player = nil }
		queue = nil
	}
}

/// AppKit reports coverage and Space switches without scanning other windows.
/// A gallery preview follows its own window independently of the desktop.
class MotionSurfaceView: NSView {
	private var screensSleeping = false

	var playbackVisible: Bool {
		!screensSleeping && !isHiddenOrHasHiddenAncestor && window?.occlusionState.contains(.visible) == true
	}

	override init(frame: NSRect) {
		super.init(frame: frame)
		// Keep observing through a temporary detach, including a wake that
		// occurs while a display is being rearranged.
		for name in [NSWorkspace.screensDidSleepNotification, NSWorkspace.screensDidWakeNotification] {
			NSWorkspace.shared.notificationCenter.addObserver(
				self, selector: #selector(screenPowerChanged(_:)), name: name, object: nil
			)
		}
	}

	required init?(coder: NSCoder) { nil }

	override func viewDidMoveToWindow() {
		super.viewDidMoveToWindow()
		let center = NotificationCenter.default
		let changed = NSWindow.didChangeOcclusionStateNotification
		center.removeObserver(self, name: changed, object: nil)
		if let window {
			center.addObserver(self, selector: #selector(occlusionChanged(_:)), name: changed, object: window)
		}
		refreshVisibility()
	}

	@objc private func occlusionChanged(_ event: Notification) {
		refreshVisibility()
	}

	override func viewDidHide() {
		super.viewDidHide()
		refreshVisibility()
	}

	override func viewDidUnhide() {
		super.viewDidUnhide()
		refreshVisibility()
	}

	@objc private func screenPowerChanged(_ event: Notification) {
		screensSleeping = event.name == NSWorkspace.screensDidSleepNotification
		refreshVisibility()
	}

	func refreshVisibility() {}
}

final class MotionView: MotionSurfaceView {
	private var playerLayer = MotionView.makePlayerLayer()
	private(set) var playback: MotionPlayback?

	private static func makePlayerLayer() -> AVPlayerLayer {
		let layer = AVPlayerLayer()
		layer.videoGravity = .resizeAspectFill
		layer.backgroundColor = NSColor.clear.cgColor
		return layer
	}

	override init(frame: NSRect) {
		super.init(frame: frame)
		wantsLayer = true
		layer = playerLayer
	}

	required init?(coder: NSCoder) { nil }

	func play(_ url: URL) { play(sources: [url]) }

	func play(sources: [URL], sharing shared: MotionPlayback? = nil) {
		if let shared {
			precondition(shared.sources == sources)
			guard playback !== shared else { return }
		} else if playback?.sources == sources, playback?.failed == false { return }
		stop()
		guard !sources.isEmpty else { return }
		playback = shared ?? MotionPlayback(sources)
		playback?.attach(playerLayer, visible: playbackVisible)
	}

	override func refreshVisibility() {
		playback?.setVisible(playbackVisible, for: playerLayer)
	}

	func stop() {
		guard let playback else { return }
		playback.detach(playerLayer)
		self.playback = nil

		// A reused layer can stay blank after a rapid switch even as the new queue advances.
		let replacement = Self.makePlayerLayer()
		replacement.frame = playerLayer.frame
		playerLayer = replacement
		layer = replacement
	}
}

private actor MotionPosters {
	static let shared = MotionPosters()
	private let cache = NSCache<NSURL, CGImage>()

	init() { cache.totalCostLimit = 32 * 1024 * 1024 }

	func image(for clip: MotionClip) async -> CGImage? {
		guard let url = clip.poster else { return nil }
		if let image = cache.object(forKey: url as NSURL) { return image }
		let options: [CFString: Any] = [
			kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 720,
			kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceShouldCacheImmediately: true
		]
		var image = CGImageSourceCreateWithURL(url as CFURL, nil).flatMap {
			CGImageSourceCreateThumbnailAtIndex($0, 0, options as CFDictionary)
		}
		if image == nil, clip.imported, !Task.isCancelled {
			image = try? await MotionLibrary.firstFrame(clip.url) // Pre-gallery import.
		}
		if let image { cache.setObject(image, forKey: url as NSURL, cost: image.bytesPerRow * image.height) }
		return image
	}
}

struct MotionThumbnail: View {
	let clip: MotionClip
	@State private var image: CGImage?

	var body: some View {
		Rectangle().fill(.quaternary)
			.overlay {
				if let image {
					Image(decorative: image, scale: 1).resizable().scaledToFill()
				} else {
					Image(systemName: "film").foregroundStyle(.secondary)
				}
			}
			.clipped()
			.accessibilityHidden(true)
			.task(id: clip.id) {
				image = nil
				let result = await MotionPosters.shared.image(for: clip)
				if !Task.isCancelled { image = result }
			}
	}
}

struct MotionPreviewRequest: Equatable {
	let clip: MotionClip
	let plan: MotionPreviewPlan

	func validatedSources() async throws -> [[URL]] {
		var choices = [[URL]: [URL]]()
		var result = [[URL]]()
		for canvas in plan.canvases {
			try Task.checkCancellation()
			let candidates = clip.previewSources(for: canvas.size)
			if let sources = choices[candidates] {
				result.append(sources)
				continue
			}
			var sources = candidates
			while let first = sources.first {
				do {
					try await MotionLibrary.validate(first)
					break
				} catch {
					try Task.checkCancellation()
					sources.removeFirst()
				}
			}
			guard !sources.isEmpty else { throw MotionLibrary.Failure.invalidMovie }
			choices[candidates] = sources
			result.append(sources)
		}
		return result
	}
}

/// Owns just the visible preview. Keep playback separate from the desktop even
/// when the same movie is selected, and never seek on a window resize.
@MainActor
private final class PreviewCanvas: MotionSurfaceView {
	private var request: MotionPreviewRequest?
	private var load: Task<Void, Never>?
	private var movies = [(AVPlayerLayer, MotionPlayback)]()
	private var observers = [NSKeyValueObservation]()
	private var generation = 0

	func show(_ request: MotionPreviewRequest, report: @escaping (Bool) -> Void) {
		guard request != self.request else { return }
		stop()
		self.request = request
		let current = generation
		wantsLayer = true
		load = Task { [weak self] in
			do {
				let lists = try await request.validatedSources()
				guard let self, current == generation else { return }
				var shared = MotionPlaybackGroup()
				for sources in lists {
					let playback = shared.playback(for: sources)
					let video = AVPlayerLayer()
					video.videoGravity = .resizeAspectFill
					layer?.addSublayer(video)
					movies.append((video, playback))
					playback.onFailure = { [weak self] in
						guard self?.generation == current else { return }
						report(false)
						self?.stop()
					}
					observers.append(video.observe(\.isReadyForDisplay, options: [.new]) { [weak self] _, _ in
						Task { @MainActor in
							guard let self, current == self.generation,
								self.movies.allSatisfy({ $0.0.isReadyForDisplay }) else { return }
							report(true)
						}
					})
					playback.attach(video, visible: playbackVisible)
				}
				needsLayout = true
			} catch {
				if !Task.isCancelled { report(false) }
			}
		}
	}

	override func refreshVisibility() {
		for (video, playback) in movies {
			playback.setVisible(playbackVisible, for: video)
		}
	}

	override func layout() {
		super.layout()
		guard let plan = request?.plan, !movies.isEmpty, bounds.width > 0 else { return }
		let scale = bounds.width / plan.bounds.width
		CATransaction.begin()
		CATransaction.setDisableActions(true)
		for ((video, _), frame) in zip(movies, plan.canvases) {
			video.frame = plan.local(frame, scale: scale)
		}
		let visible = CGMutablePath()
		for display in plan.displays {
			let inset: CGFloat = plan.displays.count > 1 ? 1.5 : 0
			let frame = plan.local(display.frame, scale: scale).insetBy(dx: inset, dy: inset)
			visible.addRoundedRect(in: frame, cornerWidth: 7, cornerHeight: 7)
		}
		let mask = CAShapeLayer()
		mask.frame = bounds
		mask.path = visible
		layer?.mask = mask
		CATransaction.commit()
	}

	func stop() {
		generation += 1
		load?.cancel()
		load = nil
		request = nil
		observers.removeAll()
		for (video, playback) in movies {
			playback.detach(video)
			video.removeFromSuperlayer()
		}
		movies.removeAll()
	}
}

private struct MotionPreview: NSViewRepresentable {
	let request: MotionPreviewRequest
	let report: (Bool) -> Void

	func makeNSView(context: Context) -> PreviewCanvas { PreviewCanvas(frame: .zero) }
	func updateNSView(_ view: PreviewCanvas, context: Context) { view.show(request, report: report) }
	static func dismantleNSView(_ view: PreviewCanvas, coordinator: ()) { view.stop() }
}

struct MotionGallery: View {
	@Environment(\.dismiss) private var dismiss
	@State private var clips = MotionLibrary.current.bundled
	@State private var selection: MotionClip
	@State private var displays: [MotionDisplay]
	@State private var oneDisplay = false
	@State private var ready: MotionPreviewRequest?
	@State private var failed: MotionPreviewRequest?
	@State private var importing: Task<Void, Never>?
	@State private var error: String?
	@State private var confirmRemoval = false
	@FocusState private var focusedID: String?
	let activeID: String?
	let layout: WallpaperLayout
	let screens: () -> [MotionDisplay]
	let apply: (String) -> Void

	init(activeID: String?, lastID: String?, layout: WallpaperLayout, screens: @escaping () -> [MotionDisplay],
		apply: @escaping (String) -> Void) {
		self.activeID = activeID
		self.layout = layout
		self.screens = screens
		self.apply = apply
		_displays = State(initialValue: screens())
		let library = MotionLibrary.current
		_selection = State(initialValue: (activeID ?? lastID).flatMap { library.clip(id: $0) } ?? library.bundled[0])
	}

	var body: some View {
		let plan = MotionPreviewPlan(displays, requested: layout, aspect: selection.importedAspect, oneDisplay: oneDisplay)
		let request = MotionPreviewRequest(clip: selection, plan: plan)
		let area = NSScreen.main?.visibleFrame.size ?? CGSize(width: 1024, height: 800)
		let width = min(900, area.width - 72)
		let height = min(768, area.height - 92)
		let ratio = plan.displays.isEmpty ? 16.0 / 9 : plan.bounds.width / plan.bounds.height
		let previewHeight = min((width - 48) / ratio, max(90, height - 430))
		VStack(alignment: .leading, spacing: 0) {
			Text("Moving Wallpapers").font(.title3.bold()).padding(.horizontal, 24).padding(.vertical, 15)
			Divider()
			VStack(alignment: .leading, spacing: 14) {
				HStack {
					VStack(alignment: .leading, spacing: 4) {
						Text(selection.title).font(.title.bold()).lineLimit(1).truncationMode(.middle).help(selection.title)
						Text(selection.imported ? "Silent loop  ·  Imported MP4" : "Silent loop  ·  20 seconds")
							.foregroundStyle(.secondary)
					}
					Spacer()
					Picker("Preview", selection: $oneDisplay) {
						Text("One display").tag(true)
						Text("My displays").tag(false)
					}
					.labelsHidden().pickerStyle(.segmented).fixedSize()
					.help("Compare the first display and the selected layout without changing your desktop.")
				}
				preview(request, size: CGSize(width: previewHeight * ratio, height: previewHeight))
				HStack {
					Text("Library").font(.headline)
					Spacer()
					if importing != nil {
						ProgressView().controlSize(.small)
						Button("Cancel Import") { importing?.cancel() }
					} else if selection.imported {
						Button("Remove…") { confirmRemoval = true }
							.disabled(selection.id == activeID)
							.help("Choose another wallpaper before removing the current video.")
					}
				}.frame(height: 22)
				library
				if let error { Text(error).foregroundStyle(.red).lineLimit(2) }
			}
			.padding(.horizontal, 24).padding(.vertical, 16)
			Divider()
			HStack {
				Text(plan.summary).foregroundStyle(.secondary)
				Spacer()
				Button("Cancel") {
					importing?.cancel()
					dismiss()
				}.keyboardShortcut(.cancelAction)
				Button("Set Wallpaper") {
					apply(selection.id)
					dismiss()
				}
				.keyboardShortcut(.defaultAction)
				.disabled(ready != request || failed == request || importing != nil)
			}
			.controlSize(.large).padding(.horizontal, 24).padding(.vertical, 14)
		}
		.frame(width: width, height: min(height, previewHeight + 430))
		.onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in
			displays = screens()
		}
		.onChange(of: request) { _, _ in
			ready = nil
			failed = nil
		}
		.task {
			let loaded = await Task.detached { MotionLibrary.current.all }.value
			if !Task.isCancelled { clips = loaded }
		}
		.onDisappear { importing?.cancel() }
		.alert("Remove this video from Webby?", isPresented: $confirmRemoval) {
			Button("Remove", role: .destructive) {
				do {
					try MotionLibrary.current.remove(selection)
					clips.removeAll { $0.id == selection.id }
					selection = clips.first { $0.id == activeID } ?? clips[0]
				} catch { self.error = "Couldn’t remove this copy. Try again." }
			}
			Button("Cancel", role: .cancel) {}
		} message: { Text("Your original file will stay where it is.") }
	}

	private func preview(_ request: MotionPreviewRequest, size: CGSize) -> some View {
		let plan = request.plan
		return VStack(spacing: 7) {
			ZStack {
				if plan.displays.isEmpty {
					Text("Waiting for a display")
				} else if failed == request {
					VStack {
						Text("Video unavailable. Choose another wallpaper or try again.")
						Button("Retry") { failed = nil }
					}
				} else {
					MotionPreview(request: request) { success in
						if success {
							ready = request
						} else {
							ready = nil
							failed = request
						}
					}
					.frame(width: size.width, height: size.height)
					.accessibilityHidden(true)
					if ready != request { ProgressView() }
				}
			}
			.frame(maxWidth: .infinity).frame(height: size.height)
			if !plan.displays.isEmpty {
				let scale = size.width / plan.bounds.width
				let frames = plan.displays.map { plan.local($0.frame, scale: scale) }
				let fits = frames.allSatisfy { frame in
					frame.width >= 100 && frames.filter { $0.minX < frame.maxX && $0.maxX > frame.minX }.count == 1
				}
				ZStack(alignment: .topLeading) {
					if fits {
						ForEach(plan.displays.indices, id: \.self) { i in
							Text(plan.displays[i].resolution).frame(width: frames[i].width).offset(x: frames[i].minX)
						}
					} else {
						Text(plan.displays.map(\.resolution).joined(separator: "   ·   ")).lineLimit(1)
					}
				}
				.font(.caption).monospacedDigit().foregroundStyle(.secondary)
				.frame(width: fits ? size.width : nil, height: 16, alignment: .leading)
			}
		}
	}

	private var library: some View {
		ScrollViewReader { scroll in
			ScrollView {
				LazyVGrid(columns: [GridItem(.adaptive(minimum: 206, maximum: 300), spacing: 16)], spacing: 16) {
					ForEach(clips) { clip in
						card(clip).id(clip.id)
					}
					Button(action: importMovie) {
						VStack(spacing: 8) {
							Image(systemName: "plus").font(.title)
							Text("Import MP4…").fontWeight(.medium)
						}
						.frame(maxWidth: .infinity).frame(height: 125)
						.background(.quaternary.opacity(0.25), in: RoundedRectangle(cornerRadius: 10))
						.overlay(RoundedRectangle(cornerRadius: 10).stroke(.secondary, style: StrokeStyle(dash: [4, 3])))
						.contentShape(Rectangle())
					}.buttonStyle(.plain)
				}.padding(5)
			}
			.onChange(of: selection.id) { _, id in scroll.scrollTo(id) }
			.onChange(of: clips, initial: true) { _, _ in scroll.scrollTo(selection.id) }
		}
		.disabled(importing != nil)
	}

	private func card(_ clip: MotionClip) -> some View {
		let current = activeID == clip.id
		let selected = selection.id == clip.id
		return Button {
			selection = clip
			error = nil
		} label: {
			VStack(spacing: 7) {
				MotionThumbnail(clip: clip)
					.frame(height: 102)
					.clipShape(RoundedRectangle(cornerRadius: 9))
					.overlay(RoundedRectangle(cornerRadius: 12).inset(by: -3)
						.stroke(selected ? Color.accentColor : .clear, lineWidth: 3))
				HStack {
					Text(clip.title).lineLimit(1).truncationMode(.middle)
					Spacer(minLength: 4)
					if current {
						Label("Current", systemImage: "checkmark").foregroundStyle(.tint).fixedSize()
					}
				}.font(.callout.weight(.medium))
			}.contentShape(Rectangle())
		}
		.buttonStyle(.plain)
		.focused($focusedID, equals: clip.id)
		.accessibilityLabel(clip.title)
		.accessibilityValue(current ? "Current wallpaper" : "")
		.accessibilityAddTraits(selected ? .isSelected : [])
		.help(clip.title)
		.onKeyPress(keys: [.leftArrow, .rightArrow]) { key in
			guard let index = clips.firstIndex(of: clip) else { return .ignored }
			let next = index + (key.key == .leftArrow ? -1 : 1)
			guard clips.indices.contains(next) else { return .ignored }
			selection = clips[next]
			focusedID = selection.id
			return .handled
		}
	}

	private func importMovie() {
		let panel = NSOpenPanel()
		panel.allowedContentTypes = [.mpeg4Movie]
		panel.message = "Webby keeps its own copy and plays it without sound."
		guard panel.runModal() == .OK, let url = panel.url else { return }
		error = nil
		importing = Task {
			defer { importing = nil }
			do {
				let added = try await MotionLibrary.current.add(url)
				guard !Task.isCancelled else {
					try? MotionLibrary.current.remove(added)
					return
				}
				clips.append(added)
				selection = added
			} catch {
				if !Task.isCancelled { self.error = "Couldn’t import this video. Choose a readable H.264 MP4." }
			}
		}
	}
}
