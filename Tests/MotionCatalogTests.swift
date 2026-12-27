import Foundation

// The playback suite calls the same check before starting AppKit.
#if !MOTION_PLAYBACK_TESTS
@main
#endif
struct MotionCatalogTests {
	// Keep the expected order and spelling independent of the manifest under test.
	private static let expected: [(id: String, title: String)] = [
		("Fjord", "Northern Fjord"), ("Orbit", "Orbital Dawn"),
		("Meadow", "Summer Rise"), ("Turtle", "Astral Tide"),
		("Neon", "Lumen District"), ("Meridian", "Brass Meridian"),
		("Cirrus", "Sky Cathedral"), ("Grove", "Viridian Falls"),
		("Rain", "Rain on Glass"), ("Swell", "Glass Swell"),
		("Selene", "Mare Alba"), ("Vault", "Deepworks"),
		("Coupe", "Second Shift"), ("Pulse", "Signal Garden"),
		("Mica", "Mica"), ("Koi", "Brocade Pond"),
		("Ochre", "Saffron Gate"), ("Drift", "Lantern Drift"),
		("Tram", "Last Tram"), ("Beacon", "Beacon Point"),
		("Poppy", "Ember Bloom"), ("Flotilla", "Paper Fleet")
	]

	static func main() {
		let library = MotionLibrary(resources: URL(fileURLWithPath: "Motion", isDirectory: true),
			imports: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
		verify(library)
	}

	private static func fail(_ message: String) -> Never {
		FileHandle.standardError.write(Data("Motion catalog check failed. \(message)\n".utf8))
		exit(EXIT_FAILURE)
	}

	static func verify(_ library: MotionLibrary) {
		guard let scenes = try? MotionLibrary.illustrations(in: library.resources),
			scenes.elementsEqual(expected.dropFirst(2), by: { $0.id == $1.id && $0.title == $1.title })
		else { fail("Expected all 20 illustration IDs and titles in gallery order in Illustrations.json.") }

		let suffixes = [".mp4", "QHD.mp4", "UHD.mp4", "Compact.mp4", "Panorama.mp4", "Wide.mp4", ".jpg", "Compact.jpg"]
		for scene in scenes {
			let names = Set(suffixes.map { scene.id + $0 })
			precondition(scene.available(in: names))
			for file in names {
				precondition(!scene.available(in: names.subtracting([file])))
			}
		}

		let staging = CommandLine.arguments.dropFirst().elementsEqual(["--allow-partial"])
		let files = Set((try? FileManager.default.contentsOfDirectory(atPath: library.resources.path)) ?? [])
		func complete(_ id: String) -> Bool { suffixes.allSatisfy { files.contains(id + $0) } }
		let required = expected.prefix(2) + expected.dropFirst(2).filter { !staging || complete($0.id) }
		let missing = required.filter { !complete($0.id) }.map(\.id)
		if !missing.isEmpty {
			fail("Missing or incomplete scenes: \(missing.joined(separator: ", ")).")
		}
		guard library.bundled.elementsEqual(required, by: { $0.id == $1.id && $0.title == $1.title }) else {
			fail("Expected \(required.count) built-ins with matching IDs and titles in gallery order. Found \(library.bundled.count).")
		}
		for clip in library.bundled {
			precondition(!clip.imported && library.clip(id: clip.id) == clip)
			precondition(clip.sources(for: .wide).count == 2 && clip.sources(for: .uhd).count == 2)
		}
		print("Verified \(required.count) of \(expected.count) built-ins in gallery order\(staging ? " (staging)" : "").")
	}
}
