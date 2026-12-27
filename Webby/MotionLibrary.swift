import Foundation
import AVFoundation
import ImageIO
import UniformTypeIdentifiers

struct MotionClip: Identifiable, Equatable {
	let id: String
	let title: String
	let url: URL
	let poster: URL?
	var imported: Bool { UUID(uuidString: id) != nil }

	var importedAspect: CGFloat?

	static func aspect(of url: URL) -> CGFloat {
		let sidecar = url.deletingLastPathComponent().appendingPathComponent("aspect.txt")
		guard let value = try? String(contentsOf: sidecar, encoding: .utf8),
			let aspect = Double(value), aspect.isFinite, aspect > 0
		else { return 16.0 / 9 } // Legacy imports can always use manual Span.
		return aspect
	}

	// Keep the desktop framing while using the smaller variant in the gallery.
	func previewSources(for canvas: CGSize) -> [URL] {
		let best = MotionFormat.best(for: canvas)
		let family: MotionFormat = (best.fallback ?? best) == .compact ? .wide : .uhd
		return sources(for: family).reversed()
	}

	func sources(for format: MotionFormat) -> [URL] {
		guard !imported else { return [url] }
		let formats = [format, format.fallback].compactMap { $0 }
		return formats.map { url.deletingLastPathComponent().appendingPathComponent(id + $0.rawValue + ".mp4") }
			.filter { FileManager.default.isReadableFile(atPath: $0.path) }
	}
}

struct MotionLibrary {
	static let current = MotionLibrary(
		resources: Bundle.main.resourceURL!.appendingPathComponent("Motion"),
		imports: URL.applicationSupportDirectory.appendingPathComponent("Webby/Motion")
	)

	let resources: URL
	let imports: URL
	let bundled: [MotionClip]

	struct Illustration: Decodable {
		let id: String
		let title: String

		func available(in files: Set<String>) -> Bool {
			files.contains(id + ".jpg") && files.contains(id + "Compact.jpg")
				&& MotionFormat.allCases.allSatisfy { files.contains(id + $0.rawValue + ".mp4") }
		}
	}

	static func illustrations(in resources: URL) throws -> [Illustration] {
		let data = try Data(contentsOf: resources.appendingPathComponent("Illustrations.json"))
		return try JSONDecoder().decode([Illustration].self, from: data)
	}

	init(resources: URL, imports: URL) {
		self.resources = resources
		self.imports = imports
		let originals = [Illustration(id: "Fjord", title: "Northern Fjord"), Illustration(id: "Orbit", title: "Orbital Dawn")]
		// A render can be staged one complete scene at a time. Scan the bundle
		// once, without opening any videos or changing saved wallpaper IDs.
		let files = Set((try? FileManager.default.contentsOfDirectory(atPath: resources.path)) ?? [])
		let additions = (try? Self.illustrations(in: resources)) ?? []
		let ready = additions.filter { $0.available(in: files) }
		bundled = (originals + ready).map { scene in
			let (id, title) = (scene.id, scene.title)
			return MotionClip(id: id, title: title, url: resources.appendingPathComponent(id + ".mp4"),
				poster: resources.appendingPathComponent(id + ".jpg"))
		}
	}

	var all: [MotionClip] {
		let folders = (try? FileManager.default.contentsOfDirectory(atPath: imports.path)) ?? []
		return bundled + folders.compactMap { importedClip(id: $0) }.sorted {
			$0.title.localizedStandardCompare($1.title) == .orderedAscending
		}
	}

	func clip(id: String) -> MotionClip? {
		bundled.first { $0.id == id } ?? importedClip(id: id)
	}

	private func importedClip(id: String) -> MotionClip? {
		guard UUID(uuidString: id)?.uuidString == id else { return nil }
		let folder = imports.appendingPathComponent(id)
		let movie = folder.appendingPathComponent("loop.mp4")
		guard FileManager.default.isReadableFile(atPath: movie.path),
			let title = try? String(contentsOf: folder.appendingPathComponent("title.txt"), encoding: .utf8)
		else { return nil }
		return MotionClip(id: id, title: title, url: movie, poster: folder.appendingPathComponent("poster.jpg"),
			importedAspect: MotionClip.aspect(of: movie))
	}

	enum Failure: LocalizedError {
		case invalidMovie
		var errorDescription: String? { "Choose a playable MP4 video. H.264 works on both Mac and Windows." }
	}

	@discardableResult
	static func validate(_ movie: URL) async throws -> Double {
		let input = try FileHandle(forReadingFrom: movie)
		defer { try? input.close() }
		guard try input.read(upToCount: 8)?.suffix(4) == Data("ftyp".utf8) else {
			throw Failure.invalidMovie
		}
		let asset = AVURLAsset(url: movie)
		let duration = try await asset.load(.duration).seconds
		guard duration.isFinite, duration > 0,
			try await asset.load(.isPlayable),
			let track = try await asset.loadTracks(withMediaType: .video).first,
			try await track.load(.isDecodable)
		else { throw Failure.invalidMovie }
		let size = try await track.load(.naturalSize)
		let transform = try await track.load(.preferredTransform)
		let oriented = size.applying(transform)
		let aspect = abs(oriented.width / oriented.height)
		guard aspect.isFinite, aspect > 0 else { throw Failure.invalidMovie }
		return aspect
	}

	func add(_ source: URL) async throws -> MotionClip {
		let access = source.startAccessingSecurityScopedResource()
		defer { if access { source.stopAccessingSecurityScopedResource() } }
		guard source.isFileURL, source.pathExtension.lowercased() == "mp4",
			(try source.resourceValues(forKeys: [.isRegularFileKey])).isRegularFile == true
		else { throw Failure.invalidMovie }
		let id = UUID().uuidString
		let folder = imports.appendingPathComponent(id)
		let movie = folder.appendingPathComponent("loop.mp4")
		let title = source.deletingPathExtension().lastPathComponent
		try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
		do {
			try Self.copy(source, to: movie)
			let aspect = try await Self.validate(movie)
			let poster = folder.appendingPathComponent("poster.jpg")
			let frame = try await Self.firstFrame(movie)
			try Task.checkCancellation()
			if let output = CGImageDestinationCreateWithURL(poster as CFURL, UTType.jpeg.identifier as CFString, 1, nil) {
				CGImageDestinationAddImage(output, frame, nil)
				_ = CGImageDestinationFinalize(output)
			}
			try Task.checkCancellation()
			try String(aspect).write(to: folder.appendingPathComponent("aspect.txt"), atomically: true, encoding: .utf8)
			try title.write(to: folder.appendingPathComponent("title.txt"), atomically: true, encoding: .utf8)
			try Task.checkCancellation()
			return MotionClip(id: id, title: title, url: movie, poster: poster, importedAspect: aspect)
		} catch {
			try? FileManager.default.removeItem(at: folder)
			throw error
		}
	}

	private static func copy(_ source: URL, to movie: URL) throws {
		try Task.checkCancellation()
		let input = try FileHandle(forReadingFrom: source)
		defer { try? input.close() }
		guard FileManager.default.createFile(atPath: movie.path, contents: nil) else { throw CocoaError(.fileWriteUnknown) }
		let output = try FileHandle(forWritingTo: movie)
		defer { try? output.close() }
		while let data = try input.read(upToCount: 1024 * 1024), !data.isEmpty {
			try Task.checkCancellation()
			try output.write(contentsOf: data)
		}
		try Task.checkCancellation()
	}

	static func firstFrame(_ movie: URL) async throws -> CGImage {
		let generator = AVAssetImageGenerator(asset: AVURLAsset(url: movie))
		generator.appliesPreferredTrackTransform = true
		generator.maximumSize = CGSize(width: 720, height: 720)
		return try await generator.image(at: .zero).image
	}

	func remove(_ clip: MotionClip) throws {
		guard importedClip(id: clip.id) == clip else { return }
		try FileManager.default.removeItem(at: imports.appendingPathComponent(clip.id))
	}
}
