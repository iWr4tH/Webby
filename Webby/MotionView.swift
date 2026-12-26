import SwiftUI
import AVFoundation
import UniformTypeIdentifiers

/// All slices of one panorama attach to the same player and timebase.
/// The gallery uses a separate playback so previewing never seeks the desktop.
@MainActor
final class MotionPlayback {
	let sources: [URL]
	private(set) var movie: URL
	private var queue = AVQueuePlayer()
	private var looper: AVPlayerLooper?
	private var status: NSKeyValueObservation?
	private var itemStatus: NSKeyValueObservation?
	private let layers = NSHashTable<AVPlayerLayer>.weakObjects()

	init(_ sources: [URL]) {
		self.sources = sources
		movie = sources[0]
		start()
	}

	private func start() {
		queue.isMuted = true
		queue.preventsDisplaySleepDuringVideoPlayback = false
		queue.allowsExternalPlayback = false
		looper = AVPlayerLooper(player: queue, templateItem: AVPlayerItem(url: movie))
		for layer in layers.allObjects { layer.player = queue }
		if sources.count > 1 && movie == sources.first {
			status = looper?.observe(\.status, options: [.initial, .new]) { [weak self] loop, _ in
				if loop.status == .failed { Task { @MainActor in self?.fallBack() } }
			}
			itemStatus = queue.observe(\.currentItem?.status, options: [.initial, .new]) { [weak self] player, _ in
				if player.currentItem?.status == .failed { Task { @MainActor in self?.fallBack() } }
			}
		}
		queue.play()
	}

	private func fallBack() {
		guard movie == sources.first, sources.count > 1, !layers.allObjects.isEmpty else { return }
		stop()
		queue = AVQueuePlayer()
		movie = sources[1]
		start()
	}

	func attach(_ layer: AVPlayerLayer) {
		layers.add(layer)
		layer.player = queue
	}

	func detach(_ layer: AVPlayerLayer) {
		layer.player = nil
		layers.remove(layer)
		if layers.allObjects.isEmpty { stop() }
	}

	private func stop() {
		status = nil
		itemStatus = nil
		queue.pause()
		looper?.disableLooping()
		looper = nil
		queue.removeAllItems()
	}
}

final class MotionView: NSView {
	private let playerLayer = AVPlayerLayer()
	private(set) var playback: MotionPlayback?

	override init(frame: NSRect) {
		super.init(frame: frame)
		wantsLayer = true
		layer = playerLayer
		playerLayer.videoGravity = .resizeAspectFill
		playerLayer.backgroundColor = NSColor.clear.cgColor
	}

	required init?(coder: NSCoder) { nil }

	func play(_ url: URL) { play(sources: [url]) }

	func play(sources: [URL], sharing shared: MotionPlayback? = nil) {
		if let shared {
			guard playback !== shared else { return }
		} else if playback?.sources == sources { return }
		stop()
		guard !sources.isEmpty else { return }
		playback = shared ?? MotionPlayback(sources)
		playback?.attach(playerLayer)
	}

	func stop() {
		playback?.detach(playerLayer)
		playback = nil
	}
}

private struct MotionPreview: NSViewRepresentable {
	let url: URL

	func makeNSView(context: Context) -> MotionView { MotionView(frame: .zero) }
	func updateNSView(_ view: MotionView, context: Context) { view.play(url) }
	static func dismantleNSView(_ view: MotionView, coordinator: ()) { view.stop() }
}

struct MotionGallery: View {
	@Environment(\.dismiss) private var dismiss
	@State private var clips = MotionLibrary.current.all
	@State private var selection: MotionClip
	@State private var busy = false
	@State private var previewRow = false
	@State private var validated: MotionClip?
	@State private var error: String?
	@State private var confirmRemoval = false
	let activeID: String?
	let apply: (String) -> Void

	init(activeID: String?, apply: @escaping (String) -> Void) {
		self.activeID = activeID
		self.apply = apply
		let library = MotionLibrary.current
		_selection = State(initialValue: activeID.flatMap { library.clip(id: $0) } ?? library.bundled[0])
	}

	var body: some View {
		let row = previewRow && !selection.imported
		let previewURL = row ? selection.sources(for: .compact).first ?? selection.url : selection.url
		let height: CGFloat = row ? 120 : 360
		VStack(alignment: .leading, spacing: 16) {
			HStack {
				Text("Moving Wallpapers").font(.title2.bold())
				Spacer()
				Button(action: importMovie) { Label("Import MP4…", systemImage: "plus") }
			}
			ZStack {
				Color.black
				ZStack {
					if let poster = selection.poster,
						let still = NSImage(contentsOf: row ? previewURL.deletingPathExtension().appendingPathExtension("jpg") : poster) {
						Image(nsImage: still).resizable().scaledToFill()
					}
					if validated == selection {
						MotionPreview(url: previewURL)
					} else if error == nil {
						ProgressView()
					}
				}
				.frame(width: 640, height: height)
				.clipped()
				if row {
					ForEach([1, 2], id: \.self) { position in
						Rectangle().fill(.black).frame(width: 3, height: height)
							.offset(x: 640 * (CGFloat(position) / 3 - 0.5))
					}
				}
			}
				.task(id: selection.id) {
					validated = nil
					error = nil
					do {
						try await MotionLibrary.validate(selection.url)
						if !Task.isCancelled { validated = selection }
					} catch {
						if !Task.isCancelled { self.error = "Video unavailable. Choose another wallpaper." }
					}
				}
				.frame(width: 640, height: 360)
				.overlay(alignment: .bottomLeading) {
					LinearGradient(colors: [.clear, .black.opacity(0.8)], startPoint: .top, endPoint: .bottom)
						.frame(height: 106)
						.overlay(alignment: .bottomLeading) {
							VStack(alignment: .leading, spacing: 4) {
								Text(selection.title).font(.system(size: 23, weight: .semibold)).lineLimit(1)
								Label("Silent loop", systemImage: "repeat").foregroundStyle(.white.opacity(0.8))
							}.foregroundStyle(.white).padding(18)
						}
				}
				.clipShape(RoundedRectangle(cornerRadius: 13))
			HStack(spacing: 12) {
				ForEach(clips.filter { !$0.imported }) { clip in
					Button { selection = clip } label: {
						HStack(spacing: 10) {
							if let url = clip.poster, let image = NSImage(contentsOf: url) {
								Image(nsImage: image).resizable().frame(width: 88, height: 50)
									.clipShape(RoundedRectangle(cornerRadius: 6))
							}
							Text(clip.title).fontWeight(.medium)
							Spacer()
							if selection == clip {
								Image(systemName: "checkmark.circle.fill").foregroundStyle(.tint)
							}
						}
						.padding(7)
						.background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 10))
						.overlay(RoundedRectangle(cornerRadius: 10)
							.strokeBorder(selection == clip ? Color.accentColor : .clear, lineWidth: 2))
						.contentShape(Rectangle())
					}.buttonStyle(.plain)
				}
			}
			if clips.contains(where: \.imported) {
				HStack {
					Menu(selection.imported ? selection.title : "My videos") {
						ForEach(clips.filter(\.imported)) { clip in
							Button(clip.title) { selection = clip }
						}
					}.lineLimit(1)
					if selection.imported {
						Button("Remove…") { confirmRemoval = true }.disabled(selection.id == activeID)
					}
				}
			}
			if let error { Text(error).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true) }
			HStack {
				if !selection.imported {
					Toggle("Preview three displays", isOn: $previewRow)
						.toggleStyle(.checkbox)
						.help("Compare the panorama without changing your display settings.")
				}
				if busy { ProgressView().controlSize(.small) }
				Spacer()
				Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
				Button("Set Wallpaper") {
					apply(selection.id)
					dismiss()
				}.keyboardShortcut(.defaultAction).disabled(validated != selection)
			}
		}
		.disabled(busy)
		.frame(width: 640)
		.padding(22)
		.alert("Remove this video from Webby?", isPresented: $confirmRemoval) {
			Button("Remove", role: .destructive) {
				do {
					try MotionLibrary.current.remove(selection)
					clips = MotionLibrary.current.all
					selection = clips[0]
				} catch { self.error = error.localizedDescription }
			}
			Button("Cancel", role: .cancel) {}
		} message: { Text("Your original file will stay where it is.") }
	}

	private func importMovie() {
		let panel = NSOpenPanel()
		panel.allowedContentTypes = [.mpeg4Movie]
		panel.message = "Webby keeps its own copy and plays it without sound."
		guard panel.runModal() == .OK, let url = panel.url else { return }
		busy = true
		error = nil
		Task {
			defer { busy = false }
			do {
				selection = try await MotionLibrary.current.add(url)
				clips = MotionLibrary.current.all
			} catch { self.error = error.localizedDescription }
		}
	}
}
