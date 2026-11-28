import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import Darwin

private struct TestFailure: Error, CustomStringConvertible {
    let description: String
}

@main
private enum ResizeEngineTests {
    private static var assertions = 0
    private static var cases = 0

    static func main() {
        do {
            try runTests()
        } catch {
            FileHandle.standardError.write(Data("FAIL: \(error)\n".utf8))
            exit(EXIT_FAILURE)
        }
    }

    private static func runTests() throws {
        let root = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
            .appendingPathComponent("PhotoResize-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        try run("JPEG, PNG, HEIC and HEIF; dimensions; unchanged originals") {
            let directory = try folder("formats", in: root)
            let formats: [(String, String)] = [
                ("jpg", UTType.jpeg.identifier), ("jpeg", UTType.jpeg.identifier),
                ("JPG", UTType.jpeg.identifier), ("png", UTType.png.identifier),
                ("heic", UTType.heic.identifier), ("heif", UTType.heic.identifier)
            ]
            for (index, format) in formats.enumerated() {
                let (extensionName, type) = format
                let source = directory.appendingPathComponent("photo-\(index).\(extensionName)")
                try fixture(source, type: type, width: 400, height: 200)
                let original = try Data(contentsOf: source)
                let result = ResizeEngine.resize(source, options: options(directory, size: 120))
                try expect(result.outcome == .created, "\(extensionName): \(result.message ?? result.outcome.rawValue)")
                let output = try requireOutput(result)
                let image = try readImage(output)
                try expect(image.width == 120 && image.height == 60, "\(extensionName): wrong aspect ratio/dimensions")
                try expect(try Data(contentsOf: source) == original, "\(extensionName): original changed")
                try expect(CGImageSourceGetType(try readSource(output)) as String? == UTType.jpeg.identifier, "Output is not JPEG")
            }
        }

        try run("EXIF rotation is baked into pixels") {
            let directory = try folder("orientation", in: root)
            let source = directory.appendingPathComponent("portrait.jpg")
            try fixture(source, type: UTType.jpeg.identifier, width: 400, height: 200, orientation: 6)
            let result = ResizeEngine.resize(source, options: options(directory, size: 120))
            try expect(result.outcome == .created, result.message ?? "Orientation resize failed")
            let output = try requireOutput(result)
            let image = try readImage(output)
            try expect(image.width == 60 && image.height == 120, "Orientation did not rotate dimensions")
            let properties = CGImageSourceCopyPropertiesAtIndex(try readSource(output), 0, nil) as? [CFString: Any]
            let orientation = (properties?[kCGImagePropertyOrientation] as? NSNumber)?.intValue ?? 1
            try expect(orientation == 1, "Output retains a rotation tag")
        }

        try run("All eight EXIF orientations preserve asymmetric pixels and RGB profile") {
            let directory = try folder("all-orientations", in: root)
            let mappings = [
                [0, 1, 2, 3], [1, 0, 3, 2], [3, 2, 1, 0], [2, 3, 0, 1],
                [0, 2, 1, 3], [2, 0, 3, 1], [3, 1, 2, 0], [1, 3, 0, 2]
            ]
            for orientation in 1...8 {
                let source = directory.appendingPathComponent("quadrants-\(orientation).png")
                try fixture(source, type: UTType.png.identifier, width: 400, height: 200,
                            orientation: orientation, colorSpace: CGColorSpace(name: CGColorSpace.displayP3)!, quadrants: true)
                let rawImage = try readImage(source)
                let colors = try [
                    (rawImage.width / 4, rawImage.height / 4), (rawImage.width * 3 / 4, rawImage.height / 4),
                    (rawImage.width / 4, rawImage.height * 3 / 4), (rawImage.width * 3 / 4, rawImage.height * 3 / 4)
                ].map { try pixel(rawImage, x: $0.0, y: $0.1) }
                try expect(Set(colors.map { String(describing: $0) }).count == 4, "Orientation fixture is not asymmetric")
                let result = ResizeEngine.resize(source, options: options(directory, quality: 100))
                try expect(result.outcome == .created, result.message ?? "Orientation \(orientation) failed")
                let image = try readImage(requireOutput(result))
                let swapsAxes = orientation >= 5
                try expect(image.width == (swapsAxes ? 50 : 100) && image.height == (swapsAxes ? 100 : 50), "Orientation \(orientation) changed pixel geometry")
                try expect(image.colorSpace?.name == CGColorSpace.displayP3, "Orientation \(orientation) lost Display P3")
                let points = [
                    (image.width / 4, image.height / 4), (image.width * 3 / 4, image.height / 4),
                    (image.width / 4, image.height * 3 / 4), (image.width * 3 / 4, image.height * 3 / 4)
                ]
                for (index, point) in points.enumerated() {
                    let actual = try pixel(image, x: point.0, y: point.1)
                    let expected = colors[mappings[orientation - 1][index]]
                    try expect(zip(actual, expected).allSatisfy { abs(Int($0.0) - Int($0.1)) <= 20 },
                               "Orientation \(orientation), quadrant \(index): expected \(expected), received \(actual)")
                }
            }
        }

        try run("JPEG and PNG retain EXIF, GPS, IPTC, TIFF and DPI after rotation") {
            let directory = try folder("metadata", in: root)
            let metadata: [CFString: Any] = [
                kCGImagePropertyDPIWidth: 300,
                kCGImagePropertyDPIHeight: 150,
                kCGImagePropertyExifDictionary: [
                    kCGImagePropertyExifDateTimeOriginal: "2021:02:03 04:05:06",
                    kCGImagePropertyExifUserComment: "Synthetic EXIF comment",
                    kCGImagePropertyExifPixelXDimension: 400,
                    kCGImagePropertyExifPixelYDimension: 200
                ],
                kCGImagePropertyExifAuxDictionary: [kCGImagePropertyExifAuxLensModel: "Synthetic lens"],
                kCGImagePropertyGPSDictionary: [
                    kCGImagePropertyGPSLatitude: 52.2297,
                    kCGImagePropertyGPSLatitudeRef: "N",
                    kCGImagePropertyGPSLongitude: 21.0122,
                    kCGImagePropertyGPSLongitudeRef: "E"
                ],
                kCGImagePropertyIPTCDictionary: [kCGImagePropertyIPTCCaptionAbstract: "Synthetic caption"],
                kCGImagePropertyTIFFDictionary: [
                    kCGImagePropertyTIFFImageDescription: "Synthetic caption",
                    kCGImagePropertyTIFFArtist: "Synthetic Author",
                    kCGImagePropertyTIFFXResolution: 300,
                    kCGImagePropertyTIFFYResolution: 150,
                    kCGImagePropertyTIFFResolutionUnit: 2
                ]
            ]
            for (extensionName, type) in [("jpg", UTType.jpeg.identifier), ("png", UTType.png.identifier)] {
                for orientation in [1, 6] {
                    let source = directory.appendingPathComponent("photo-\(extensionName)-\(orientation).\(extensionName)")
                    try fixture(source, type: type, width: 400, height: 200, orientation: orientation, metadata: metadata)
                    let original = try Data(contentsOf: source)
                    let sourceProperties = try readProperties(source)
                    let result = ResizeEngine.resize(source, options: options(directory))
                    try expect(result.outcome == .created, result.message ?? "Metadata conversion failed")
                    let outputProperties = try readProperties(requireOutput(result))
                    let expectedWidth = orientation == 6 ? 50 : 100
                    let expectedHeight = orientation == 6 ? 100 : 50
                    let sourceExif = sourceProperties[kCGImagePropertyExifDictionary] as? [CFString: Any] ?? [:]
                    let outputExif = outputProperties[kCGImagePropertyExifDictionary] as? [CFString: Any] ?? [:]
                    try expect(sourceExif[kCGImagePropertyExifDateTimeOriginal] as? String == "2021:02:03 04:05:06", "Source EXIF fixture is missing its date")
                    for key in [kCGImagePropertyExifDateTimeOriginal, kCGImagePropertyExifUserComment] {
                        try expect(outputExif[key] as? String == sourceExif[key] as? String, "EXIF field was lost: \(key)")
                    }
                    try expect((outputExif[kCGImagePropertyExifPixelXDimension] as? NSNumber)?.intValue == expectedWidth, "EXIF width is stale")
                    try expect((outputExif[kCGImagePropertyExifPixelYDimension] as? NSNumber)?.intValue == expectedHeight, "EXIF height is stale for \(extensionName), orientation \(orientation): \(outputExif)")
                    let sourceAux = sourceProperties[kCGImagePropertyExifAuxDictionary] as? [CFString: Any] ?? [:]
                    let outputAux = outputProperties[kCGImagePropertyExifAuxDictionary] as? [CFString: Any] ?? [:]
                    try expect(sourceAux[kCGImagePropertyExifAuxLensModel] as? String == "Synthetic lens", "Source ExifAux fixture is missing its lens")
                    try expect(outputAux[kCGImagePropertyExifAuxLensModel] as? String == sourceAux[kCGImagePropertyExifAuxLensModel] as? String, "ExifAux lens data changed")
                    try expect((outputProperties[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue == expectedWidth, "JPEG width is incorrect")
                    try expect((outputProperties[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue == expectedHeight, "JPEG height is incorrect")
                    try expect((outputProperties[kCGImagePropertyOrientation] as? NSNumber)?.intValue == 1, "Top-level orientation was not normalized")
                    let sourceGPS = sourceProperties[kCGImagePropertyGPSDictionary] as? [CFString: Any] ?? [:]
                    let outputGPS = outputProperties[kCGImagePropertyGPSDictionary] as? [CFString: Any] ?? [:]
                    try expect(sourceGPS.count >= 4, "Source GPS fixture is incomplete")
                    try expect(NSDictionary(dictionary: outputGPS).isEqual(NSDictionary(dictionary: sourceGPS)), "GPS fields changed")
                    let sourceIPTC = sourceProperties[kCGImagePropertyIPTCDictionary] as? [CFString: Any] ?? [:]
                    let outputIPTC = outputProperties[kCGImagePropertyIPTCDictionary] as? [CFString: Any] ?? [:]
                    try expect(sourceIPTC[kCGImagePropertyIPTCCaptionAbstract] as? String == "Synthetic caption", "Source IPTC fixture is missing its caption")
                    try expect(outputIPTC[kCGImagePropertyIPTCCaptionAbstract] as? String == sourceIPTC[kCGImagePropertyIPTCCaptionAbstract] as? String, "IPTC caption changed")
                    let sourceTIFF = sourceProperties[kCGImagePropertyTIFFDictionary] as? [CFString: Any] ?? [:]
                    let outputTIFF = outputProperties[kCGImagePropertyTIFFDictionary] as? [CFString: Any] ?? [:]
                    for key in [kCGImagePropertyTIFFArtist, kCGImagePropertyTIFFImageDescription] {
                        try expect(sourceTIFF[key] != nil, "Source TIFF fixture is missing \(key)")
                        try expect(outputTIFF[key] as? String == sourceTIFF[key] as? String, "TIFF field changed: \(key)")
                    }
                    try expect((outputTIFF[kCGImagePropertyTIFFOrientation] as? NSNumber)?.intValue == 1, "TIFF orientation was not normalized")
                    try expect((outputTIFF[kCGImagePropertyTIFFResolutionUnit] as? NSNumber)?.intValue == (sourceTIFF[kCGImagePropertyTIFFResolutionUnit] as? NSNumber)?.intValue, "TIFF resolution unit changed")
                    for (outputKey, sourceKey) in [
                        (kCGImagePropertyTIFFXResolution, orientation == 6 ? kCGImagePropertyTIFFYResolution : kCGImagePropertyTIFFXResolution),
                        (kCGImagePropertyTIFFYResolution, orientation == 6 ? kCGImagePropertyTIFFXResolution : kCGImagePropertyTIFFYResolution)
                    ] {
                        let expected = (sourceTIFF[sourceKey] as? NSNumber)?.doubleValue ?? -1
                        let actual = (outputTIFF[outputKey] as? NSNumber)?.doubleValue ?? -100
                        try expect(expected > 0 && abs(expected - actual) < 0.05, "TIFF resolution changed or was not rotated: \(outputKey)")
                    }
                    for (outputKey, sourceKey) in [
                        (kCGImagePropertyDPIWidth, orientation == 6 ? kCGImagePropertyDPIHeight : kCGImagePropertyDPIWidth),
                        (kCGImagePropertyDPIHeight, orientation == 6 ? kCGImagePropertyDPIWidth : kCGImagePropertyDPIHeight)
                    ] {
                        let expected = (sourceProperties[sourceKey] as? NSNumber)?.doubleValue ?? -1
                        let actual = (outputProperties[outputKey] as? NSNumber)?.doubleValue ?? -100
                        try expect(expected > 0 && abs(expected - actual) < 0.05, "DPI value changed or was not rotated: \(outputKey)")
                    }
                    try expect(try Data(contentsOf: source) == original, "Metadata conversion changed the original")
                }
            }
        }

        try run("Transparent PNG becomes white JPEG") {
            let directory = try folder("alpha", in: root)
            let source = directory.appendingPathComponent("transparent.png")
            try fixture(source, type: UTType.png.identifier, width: 400, height: 200, transparent: true)
            let result = ResizeEngine.resize(source, options: options(directory, size: 120, quality: 100))
            let image = try readImage(requireOutput(result))
            let white = try pixel(image, x: image.width * 3 / 4, y: image.height / 2)
            try expect(white.allSatisfy { $0 >= 245 }, "Transparent area was not flattened white: \(white)")
            let red = try pixel(image, x: image.width / 4, y: image.height / 2)
            try expect(red[0] > 220 && red[1] < 30 && red[2] < 30, "Opaque content was lost: \(red)")
        }

        try run("Wide RGB color space survives JPEG encoding") {
            let directory = try folder("color", in: root)
            let source = directory.appendingPathComponent("wide.png")
            try fixture(source, type: UTType.png.identifier, width: 400, height: 200, colorSpace: CGColorSpace(name: CGColorSpace.displayP3)!)
            let result = ResizeEngine.resize(source, options: options(directory, size: 120))
            let image = try readImage(requireOutput(result))
            try expect(image.colorSpace?.name == CGColorSpace.displayP3, "Display P3 profile was lost")
        }

        try run("Smaller/equal images and generated filenames are skipped") {
            let directory = try folder("skips", in: root)
            let source = directory.appendingPathComponent("small.png")
            try fixture(source, type: UTType.png.identifier, width: 120, height: 60)
            try expect(ResizeEngine.resize(source, options: options(directory, size: 120)).outcome == .smaller, "Equal image was resized")
            try expect(ResizeEngine.resize(source, options: options(directory, size: 200)).outcome == .smaller, "Smaller image was enlarged")
            for name in ["generated-640-q90.jpg", "generated-640-q90-2.png"] {
                try expect(ResizeEngine.resize(directory.appendingPathComponent(name), options: options(directory)).outcome == .alreadyResized, "Generated filename was not skipped")
            }
            try expect(!FileManager.default.fileExists(atPath: options(directory).outputDirectory.path), "Skip created an output directory")
        }

        try run("Unicode, spaces, newline and shell punctuation remain literal") {
            let directory = try folder("імена з пробілами", in: root)
            let source = directory.appendingPathComponent("Фото\n$(literal) 'лапки'.png")
            try fixture(source, type: UTType.png.identifier, width: 400, height: 200)
            let scan = ResizeEngine.scan([source])
            try expect(scan.files == [source], "Filename changed during scanning")
            let result = ResizeEngine.resize(source, options: options(directory))
            let output = try requireOutput(result)
            try expect(result.outcome == .created, result.message ?? "Literal path failed")
            try expect(output.lastPathComponent == "Фото\n$(literal) 'лапки'-100-q90.jpg", "Filename changed during resizing")
        }

        try run("Existing output and basename collisions never overwrite") {
            let directory = try folder("collisions", in: root)
            let first = directory.appendingPathComponent("same.png")
            let second = directory.appendingPathComponent("same.jpg")
            try fixture(first, type: UTType.png.identifier, width: 400, height: 200)
            try fixture(second, type: UTType.jpeg.identifier, width: 600, height: 400)
            let initial = ResizeEngine.resize(first, options: options(directory))
            let output = try requireOutput(initial)
            let bytes = try Data(contentsOf: output)
            try expect(initial.outcome == .created, "Initial output failed")
            try expect(ResizeEngine.resize(first, options: options(directory)).outcome == .existing, "Repeat was not skipped")
            try expect(ResizeEngine.resize(second, options: options(directory)).outcome == .existing, "Basename collision was not skipped")
            try expect(try Data(contentsOf: output) == bytes, "Existing output was overwritten")
        }

        try run("Concurrent writers publish one complete output") {
            let directory = try folder("concurrent", in: root)
            let source = directory.appendingPathComponent("shared.png")
            try fixture(source, type: UTType.png.identifier, width: 2000, height: 1000)
            let lock = NSLock()
            var results: [ResizeResult] = []
            DispatchQueue.concurrentPerform(iterations: 2) { _ in
                let result = ResizeEngine.resize(source, options: options(directory, size: 1000))
                lock.lock()
                results.append(result)
                lock.unlock()
            }
            try expect(results.filter { $0.outcome == .created }.count == 1, "Expected exactly one created output: \(results.map(\.outcome))")
            try expect(results.filter { $0.outcome == .existing }.count == 1, "Concurrent destination was not protected")
            let image = try readImage(requireOutput(results.first { $0.outcome == .created }!))
            try expect(image.width == 1000 && image.height == 500, "Concurrent output is incomplete")
            let names = try FileManager.default.contentsOfDirectory(atPath: options(directory, size: 1000).outputDirectory.path)
            try expect(names.count == 1, "Temporary file leaked: \(names)")
        }

        try run("Scan is top-level and deduplicates roots, overlaps and hard links") {
            let directory = try folder("scan", in: root)
            let source = directory.appendingPathComponent("a.png")
            try fixture(source, type: UTType.png.identifier, width: 400, height: 200)
            let other = directory.appendingPathComponent("b.txt")
            try Data("text".utf8).write(to: other)
            try Data().write(to: directory.appendingPathComponent(".DS_Store"))
            let nested = try folder("nested", in: directory)
            try fixture(nested.appendingPathComponent("hidden.png"), type: UTType.png.identifier, width: 400, height: 200)
            let alias = root.appendingPathComponent("hardlink.png")
            try FileManager.default.linkItem(at: source, to: alias)
            let result = ResizeEngine.scan([directory, source, source, directory, alias])
            try expect(Set(result.files) == Set([source, other]), "Scan recursed or omitted top-level files: \(result.files)")
            try expect(result.duplicates.count == 4, "Wrong duplicate count: \(result.duplicates)")
            try expect(result.issues.isEmpty, "Unexpected scan issues: \(result.issues)")
        }

        try run("Missing items and generated folders become scan issues") {
            let directory = try folder("scan-issues", in: root)
            let generated = try folder("Resize 640 q90", in: directory)
            try fixture(generated.appendingPathComponent("photo.jpg"), type: UTType.jpeg.identifier, width: 400, height: 200)
            let result = ResizeEngine.scan([generated, directory.appendingPathComponent("missing.jpg"), URL(string: "https://example.com/image.png")!])
            try expect(result.files.isEmpty, "Invalid/generated inputs became files")
            try expect(result.issues.count == 3, "Missing scan diagnostics")
        }

        try run("Unsupported, damaged and missing images report distinct outcomes") {
            let directory = try folder("bad-images", in: root)
            let unsupported = directory.appendingPathComponent("document.txt")
            try Data("not an image".utf8).write(to: unsupported)
            let damaged = directory.appendingPathComponent("damaged.jpg")
            try Data("broken JPEG".utf8).write(to: damaged)
            try expect(ResizeEngine.resize(unsupported, options: options(directory)).outcome == .unsupported, "Unsupported input accepted")
            for input in [damaged, directory.appendingPathComponent("missing.jpg")] {
                let result = ResizeEngine.resize(input, options: options(directory))
                try expect(result.outcome == .failed && result.message != nil, "Unreadable image lacks a failure diagnostic")
            }
        }

        try run("Invalid options and unavailable output locations fail cleanly") {
            let directory = try folder("bad-options", in: root)
            let source = directory.appendingPathComponent("photo.png")
            try fixture(source, type: UTType.png.identifier, width: 400, height: 200)
            let invalid: [ResizeOptions] = [
                options(directory, size: 0), options(directory, size: -1),
                options(directory, quality: 0), options(directory, quality: 101),
                options(directory.appendingPathComponent("missing")), options(source),
                options(URL(string: "https://example.com/output")!)
            ]
            for value in invalid {
                let result = ResizeEngine.resize(source, options: value)
                try expect(result.outcome == .failed && result.message != nil, "Invalid options/output did not fail")
            }
            let outputBlock = options(directory).outputDirectory
            try Data("do not replace".utf8).write(to: outputBlock)
            try expect(ResizeEngine.resize(source, options: options(directory)).outcome == .failed, "File occupying output directory was replaced")
            try expect(try String(contentsOf: outputBlock, encoding: .utf8) == "do not replace", "Output obstacle changed")
        }

        try run("Read-only output folder fails without changing the source") {
            let directory = try folder("read-only", in: root)
            let source = root.appendingPathComponent("readonly-source.png")
            try fixture(source, type: UTType.png.identifier, width: 400, height: 200)
            let original = try Data(contentsOf: source)
            try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: directory.path)
            defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: directory.path) }
            if getuid() == 0 {
                print("  SKIP permission denial: root can bypass mode bits")
            } else {
                let result = ResizeEngine.resize(source, options: options(directory))
                try expect(result.outcome == .failed, "Read-only output did not fail")
            }
            try expect(try Data(contentsOf: source) == original, "Failure changed original")
        }

        print("PASS: \(cases) cases, \(assertions) assertions")
    }

    private static func run(_ name: String, _ body: () throws -> Void) throws {
        do {
            try body()
            cases += 1
            print("PASS: \(name)")
        } catch {
            throw TestFailure(description: "\(name): \(error)")
        }
    }

    private static func expect(_ condition: @autoclosure () throws -> Bool, _ message: String) throws {
        assertions += 1
        if try !condition() { throw TestFailure(description: message) }
    }

    private static func options(_ directory: URL, size: Int = 100, quality: Int = 90) -> ResizeOptions {
        ResizeOptions(targetSize: size, quality: quality, outputRoot: directory)
    }

    private static func folder(_ name: String, in parent: URL) throws -> URL {
        let url = parent.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private static func fixture(
        _ url: URL, type: String, width: Int, height: Int, orientation: Int = 1,
        transparent: Bool = false, colorSpace: CGColorSpace = CGColorSpace(name: CGColorSpace.sRGB)!, quadrants: Bool = false,
        metadata: [CFString: Any] = [:]
    ) throws {
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { throw TestFailure(description: "Could not create fixture context") }
        if quadrants {
            for (index, color) in [(1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (0.0, 0.0, 1.0), (1.0, 1.0, 0.0)].enumerated() {
                context.setFillColor(red: color.0, green: color.1, blue: color.2, alpha: 1)
                context.fill(CGRect(x: index % 2 * width / 2, y: index / 2 * height / 2, width: width / 2, height: height / 2))
            }
        } else {
            context.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
            context.fill(CGRect(x: 0, y: 0, width: transparent ? width / 2 : width, height: height))
        }
        guard let image = context.makeImage(),
              let destination = CGImageDestinationCreateWithURL(url as CFURL, type as CFString, 1, nil) else {
            throw TestFailure(description: "Could not create \(type) fixture")
        }
        var properties = metadata
        properties[kCGImagePropertyOrientation] = orientation
        CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            throw TestFailure(description: "Could not encode \(type) fixture")
        }
    }

    private static func requireOutput(_ result: ResizeResult) throws -> URL {
        guard let output = result.output else {
            throw TestFailure(description: "Missing output: \(result.outcome.rawValue), \(result.message ?? "no diagnostic")")
        }
        return output
    }

    private static func readSource(_ url: URL) throws -> CGImageSource {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            throw TestFailure(description: "Could not read \(url.path)")
        }
        return source
    }

    private static func readImage(_ url: URL) throws -> CGImage {
        guard let image = CGImageSourceCreateImageAtIndex(try readSource(url), 0, nil) else {
            throw TestFailure(description: "Could not decode \(url.path)")
        }
        return image
    }

    private static func readProperties(_ url: URL) throws -> [CFString: Any] {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(try readSource(url), 0, nil) as? [CFString: Any] else {
            throw TestFailure(description: "Could not read image properties: \(url.path)")
        }
        return properties
    }

    private static func pixel(_ image: CGImage, x: Int, y: Int) throws -> [UInt8] {
        let width = image.width
        var bytes = [UInt8](repeating: 0, count: width * image.height * 4)
        let success = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: image.height,
                bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: image.height))
            return true
        }
        guard success else { throw TestFailure(description: "Could not inspect JPEG pixels") }
        let offset = (y * width + x) * 4
        return Array(bytes[offset..<(offset + 3)])
    }
}
