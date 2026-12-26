import SwiftUI
import AVFoundation
import UniformTypeIdentifiers

/// One queue per surface. The loop is silent even when websites are unmuted.
final class MotionView: NSView {
	private(set) var movie: URL?
	private let playerLayer = AVPlayerLayer()
	private var looper: AVPlayerLooper?
	private var queue: AVQueuePlayer?

	override init(frame: NSRect) {
		super.init(frame: frame)
		wantsLayer = true
		layer = playerLayer
		playerLayer.videoGravity = .resizeAspectFill
		playerLayer.backgroundColor = NSColor.clear.cgColor
	}

	required init?(coder: NSCoder) { nil }

	func play(_ url: URL) {
		guard movie != url else { return }
		stop()
		movie = url
		let player = AVQueuePlayer()
		player.isMuted = true
		player.preventsDisplaySleepDuringVideoPlayback = false
		player.allowsExternalPlayback = false
		queue = player
		looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: url))
		playerLayer.player = player
		player.play()
	}

	func stop() {
		queue?.pause()
		looper?.disableLooping()
		looper = nil
		queue?.removeAllItems()
		playerLayer.player = nil
		movie = nil
		queue = nil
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
		VStack(alignment: .leading, spacing: 16) {
			HStack {
				Text("Moving Wallpapers").font(.title2.bold())
				Spacer()
				Button(action: importMovie) { Label("Import MP4…", systemImage: "plus") }
			}
			ZStack {
				Color.black
				if let poster = selection.poster, let still = NSImage(contentsOf: poster) {
					Image(nsImage: still).resizable()
				}
				if validated == selection {
					MotionPreview(url: selection.url)
				} else if error == nil {
					ProgressView()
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
