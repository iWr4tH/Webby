import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let assetCatalog = URL(fileURLWithPath: "Webby/Assets.xcassets", isDirectory: true)
let appIcons = assetCatalog.appendingPathComponent("AppIcon.appiconset")
let menuIcons = assetCatalog.appendingPathComponent("WebbyStatus.imageset")
let space = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat) -> CGColor {
	CGColor(red: red, green: green, blue: blue, alpha: 1)
}

func drawIcon(_ pixels: Int, isMenuIcon: Bool) -> CGImage {
	let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
	let scale = CGFloat(pixels) / 1024
	context.scaleBy(x: scale, y: scale)

	if !isMenuIcon {
		let tile = CGRect(x: 70, y: 70, width: 884, height: 884)
		context.saveGState()
		context.addPath(CGPath(roundedRect: tile, cornerWidth: 206, cornerHeight: 206, transform: nil))
		context.clip()
		let gradient = CGGradient(colorsSpace: space, colors: [color(0.64, 0.17, 0.25), color(0.94, 0.46, 0.32)] as CFArray, locations: [0, 1])!
		context.drawLinearGradient(gradient, start: .init(x: 140, y: 110), end: .init(x: 910, y: 900), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
		context.restoreGState()
	}

	// Keep the marks distinct on the menu bar and on the smallest Windows icons.
	let compact = isMenuIcon || pixels <= 24
	if isMenuIcon {
		context.translateBy(x: 512, y: 512)
		context.scaleBy(x: 1.34, y: 1.34)
		context.translateBy(x: -512, y: -534)
	}

	let ink = isMenuIcon ? color(0, 0, 0) : color(1, 0.98, 0.94)
	let sun = isMenuIcon ? ink : color(1, 0.87, 0.58)
	context.setLineCap(.round)
	context.setLineWidth(compact ? 68 : 57)
	context.setStrokeColor(sun)
	context.addArc(center: CGPoint(x: 512, y: 594), radius: 116, startAngle: 0, endAngle: .pi, clockwise: false)
	context.strokePath()

	context.setStrokeColor(ink)
	let lines: [(y: CGFloat, halfWidth: CGFloat)] = [(523, 250), (405, 167), (297, 83)]
	for line in compact ? lines.prefix(2) : lines.prefix(3) {
		context.move(to: CGPoint(x: 512 - line.halfWidth, y: compact ? line.y - 48 : line.y))
		context.addLine(to: CGPoint(x: 512 + line.halfWidth, y: compact ? line.y - 48 : line.y))
	}
	context.strokePath()

	return context.makeImage()!
}

func png(_ image: CGImage) -> Data {
	let data = NSMutableData()
	let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)!
	CGImageDestinationAddImage(destination, image, nil)
	precondition(CGImageDestinationFinalize(destination))
	return data as Data
}

let manifest = try JSONSerialization.jsonObject(with: Data(contentsOf: appIcons.appendingPathComponent("Contents.json"))) as! [String: Any]
for entry in manifest["images"] as! [[String: String]] {
	let pixels = Int(entry["size"]!.split(separator: "x")[0])! * Int(entry["scale"]!.prefix(1))!
	try png(drawIcon(pixels, isMenuIcon: false)).write(to: appIcons.appendingPathComponent(entry["filename"]!))
}
try png(drawIcon(18, isMenuIcon: true)).write(to: menuIcons.appendingPathComponent("webby-status.png"))
try png(drawIcon(36, isMenuIcon: true)).write(to: menuIcons.appendingPathComponent("webby-status@2x.png"))

func append<Integer: FixedWidthInteger>(_ value: Integer, to data: inout Data) {
	var bytes = value.littleEndian
	withUnsafeBytes(of: &bytes) { data.append(contentsOf: $0) }
}

let sizes = [16, 24, 32, 48, 64, 128, 256]
var icon = Data()
append(UInt16(0), to: &icon)
append(UInt16(1), to: &icon)
append(UInt16(sizes.count), to: &icon)
let images = sizes.map { png(drawIcon($0, isMenuIcon: false)) }
var offset = 6 + sizes.count * 16
for (size, image) in zip(sizes, images) {
	icon.append(contentsOf: [UInt8(size % 256), UInt8(size % 256), 0, 0])
	append(UInt16(1), to: &icon)
	append(UInt16(32), to: &icon)
	append(UInt32(image.count), to: &icon)
	append(UInt32(offset), to: &icon)
	offset += image.count
}
for image in images {
	icon.append(image)
}
try icon.write(to: URL(fileURLWithPath: "Windows/Webby/Webby.ico"))
