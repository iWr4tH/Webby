import Foundation
import AVFoundation

struct MotionClip: Identifiable, Equatable {
	let id: String
	let title: String
	let url: URL
	let poster: URL?
	var imported: Bool { UUID(uuidString: id) != nil }

	var importedAspect: CGFloat? {
		guard imported else { return nil }
		let sidecar = url.deletingLastPathComponent().appendingPathComponent("aspect.txt")
		guard let value = try? String(contentsOf: sidecar, encoding: .utf8),
			let aspect = Double(value), aspect.isFinite, aspect > 0
		else { return 16.0 / 9 } // Legacy imports can always use manual Span.
		return aspect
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

	var bundled: [MotionClip] {
		[("Fjord", "Northern Fjord"), ("Orbit", "Orbital Dawn")].map { id, title in
			MotionClip(id: id, title: title, url: resources.appendingPathComponent(id + ".mp4"),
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
		return MotionClip(id: id, title: title, url: movie, poster: nil)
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
			try FileManager.default.copyItem(at: source, to: movie)
			let aspect = try await Self.validate(movie)
			try String(aspect).write(to: folder.appendingPathComponent("aspect.txt"), atomically: true, encoding: .utf8)
			try title.write(to: folder.appendingPathComponent("title.txt"), atomically: true, encoding: .utf8)
			return MotionClip(id: id, title: title, url: movie, poster: nil)
		} catch {
			try? FileManager.default.removeItem(at: folder)
			throw error
		}
	}

	func remove(_ clip: MotionClip) throws {
		guard importedClip(id: clip.id) == clip else { return }
		try FileManager.default.removeItem(at: imports.appendingPathComponent(clip.id))
	}
}
