import Foundation
import CoreGraphics
import CoreImage
import ImageIO
import UniformTypeIdentifiers
import Darwin

struct ResizeOptions: Sendable {
    let targetSize: Int
    let quality: Int
    let outputRoot: URL

    var outputDirectory: URL {
        outputRoot.appendingPathComponent("Resize \(targetSize) q\(quality)", isDirectory: true)
    }
}

enum ResizeOutcome: String, Sendable {
    case created, smaller, alreadyResized, existing, unsupported, failed, cancelled
}

struct ResizeResult: Sendable {
    let input: URL
    let output: URL?
    let outcome: ResizeOutcome
    let message: String?
}

struct ScanIssue: Sendable {
    let url: URL
    let message: String
}

struct ScanResult: Sendable {
    let files: [URL]
    let duplicates: [URL]
    let issues: [ScanIssue]
}

enum ResizeEngine {
    private static let supportedExtensions: Set<String> = ["jpg", "jpeg", "png", "heic", "heif"]
    private static let imageContext = CIContext(options: [.cacheIntermediates: false])

    static func scan(_ inputs: [URL]) -> ScanResult {
        var files: [URL] = []
        var duplicates: [URL] = []
        var issues: [ScanIssue] = []
        var seenInputs: Set<String> = []
        var seenFiles: Set<String> = []

        func addFile(_ url: URL) {
            if seenFiles.insert(fileIdentity(url)).inserted {
                files.append(url)
            } else {
                duplicates.append(url)
            }
        }

        for input in inputs {
            guard input.isFileURL else {
                issues.append(ScanIssue(url: input, message: "Only local files and folders are supported."))
                continue
            }
            let url = input.standardizedFileURL.resolvingSymlinksInPath()
            guard seenInputs.insert(fileIdentity(url)).inserted else {
                duplicates.append(url)
                continue
            }
            do {
                let values = try url.resourceValues(forKeys: [.isDirectoryKey, .isRegularFileKey])
                if values.isDirectory == true {
                    if matches(url.lastPathComponent, "^Resize [0-9]+ q[0-9]+$") {
                        issues.append(ScanIssue(url: url, message: "Generated output folders are not processed."))
                        continue
                    }
                    let children = try FileManager.default.contentsOfDirectory(
                        at: url, includingPropertiesForKeys: [.isRegularFileKey]
                    ).sorted { $0.lastPathComponent < $1.lastPathComponent }
                    for child in children where child.lastPathComponent != ".DS_Store" {
                        let file = child.standardizedFileURL.resolvingSymlinksInPath()
                        do {
                            if try file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true {
                                addFile(file)
                            }
                        } catch {
                            issues.append(ScanIssue(url: child, message: error.localizedDescription))
                        }
                    }
                } else if values.isRegularFile == true {
                    addFile(url)
                } else {
                    issues.append(ScanIssue(url: url, message: "This item is not a regular file or folder."))
                }
            } catch {
                issues.append(ScanIssue(url: url, message: error.localizedDescription))
            }
        }
        return ScanResult(files: files, duplicates: duplicates, issues: issues)
    }

    static func resize(_ input: URL, options: ResizeOptions) -> ResizeResult {
        autoreleasepool {
            resizeImage(input, options: options)
        }
    }

    private static func resizeImage(_ input: URL, options: ResizeOptions) -> ResizeResult {
        func result(_ outcome: ResizeOutcome, output: URL? = nil, message: String? = nil) -> ResizeResult {
            ResizeResult(input: input, output: output, outcome: outcome, message: message)
        }

        guard options.targetSize > 0, (1...100).contains(options.quality), options.outputRoot.isFileURL else {
            return result(.failed, message: "Size must be positive, quality must be between 1 and 100, and output must be a local folder.")
        }
        guard input.isFileURL, supportedExtensions.contains(input.pathExtension.lowercased()) else {
            return result(.unsupported)
        }
        let baseName = input.deletingPathExtension().lastPathComponent
        guard !matches(baseName, "-[0-9]+-q[0-9]+(-[0-9]+)?$") else {
            return result(.alreadyResized)
        }

        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(input as CFURL, sourceOptions),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? NSNumber,
              let height = properties[kCGImagePropertyPixelHeight] as? NSNumber,
              width.intValue > 0, height.intValue > 0 else {
            return result(.failed, message: "The image could not be read.")
        }
        guard max(width.intValue, height.intValue) > options.targetSize else {
            return result(.smaller)
        }

        let output = options.outputDirectory.appendingPathComponent(
            "\(baseName)-\(options.targetSize)-q\(options.quality).jpg"
        )
        if FileManager.default.fileExists(atPath: output.path) {
            return result(.existing, output: output)
        }

        let thumbnailOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: false,
            kCGImageSourceThumbnailMaxPixelSize: options.targetSize,
            kCGImageSourceShouldCacheImmediately: true
        ]
        let orientation = (properties[kCGImagePropertyOrientation] as? NSNumber)?.intValue ?? 1
        guard let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions as CFDictionary),
              let image = opaqueImage(thumbnail, orientation: orientation) else {
            return result(.failed, message: "The image could not be resized.")
        }

        do {
            let rootValues = try options.outputRoot.resourceValues(forKeys: [.isDirectoryKey])
            guard rootValues.isDirectory == true else {
                return result(.failed, message: "The output location is not a folder.")
            }
            try FileManager.default.createDirectory(at: options.outputDirectory, withIntermediateDirectories: true)
            let temporary = try temporaryFile(in: options.outputDirectory)
            defer { try? FileManager.default.removeItem(at: temporary) }

            guard let destination = CGImageDestinationCreateWithURL(
                temporary as CFURL, UTType.jpeg.identifier as CFString, 1, nil
            ) else {
                return result(.failed, message: "The JPEG output could not be opened.")
            }
            let destinationOptions = jpegProperties(from: properties, image: image, quality: options.quality)
            CGImageDestinationAddImage(destination, image, destinationOptions as CFDictionary)
            guard CGImageDestinationFinalize(destination) else {
                return result(.failed, message: "The JPEG output could not be saved.")
            }

            let status = temporary.withUnsafeFileSystemRepresentation { sourcePath in
                output.withUnsafeFileSystemRepresentation { outputPath in
                    renamex_np(sourcePath!, outputPath!, UInt32(RENAME_EXCL))
                }
            }
            guard status == 0 else {
                let code = errno
                if code == EEXIST || code == ENOTEMPTY {
                    return result(.existing, output: output)
                }
                throw NSError(domain: NSPOSIXErrorDomain, code: Int(code))
            }
            return result(.created, output: output)
        } catch {
            return result(.failed, message: error.localizedDescription)
        }
    }

    private static func jpegProperties(from source: [CFString: Any], image: CGImage, quality: Int) -> [CFString: Any] {
        var properties: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: Double(quality) / 100,
            kCGImagePropertyOrientation: 1
        ]
        for key in [kCGImagePropertyExifAuxDictionary, kCGImagePropertyGPSDictionary, kCGImagePropertyIPTCDictionary] {
            properties[key] = source[key]
        }

        var exif = source[kCGImagePropertyExifDictionary] as? [CFString: Any] ?? [:]
        exif[kCGImagePropertyExifPixelXDimension] = image.width
        exif[kCGImagePropertyExifPixelYDimension] = image.height
        properties[kCGImagePropertyExifDictionary] = exif

        var tiff = source[kCGImagePropertyTIFFDictionary] as? [CFString: Any] ?? [:]
        tiff[kCGImagePropertyTIFFOrientation] = 1
        // These storage dimensions describe the old raster; JPEG writes its own dimensions.
        tiff.removeValue(forKey: "ImageWidth" as CFString)
        tiff.removeValue(forKey: "ImageLength" as CFString)

        let orientation = (source[kCGImagePropertyOrientation] as? NSNumber)?.intValue ?? 1
        let swapsAxes = (5...8).contains(orientation)
        properties[kCGImagePropertyDPIWidth] = source[swapsAxes ? kCGImagePropertyDPIHeight : kCGImagePropertyDPIWidth]
        properties[kCGImagePropertyDPIHeight] = source[swapsAxes ? kCGImagePropertyDPIWidth : kCGImagePropertyDPIHeight]
        if swapsAxes {
            let xResolution = tiff[kCGImagePropertyTIFFXResolution]
            tiff[kCGImagePropertyTIFFXResolution] = tiff[kCGImagePropertyTIFFYResolution]
            tiff[kCGImagePropertyTIFFYResolution] = xResolution
        }
        properties[kCGImagePropertyTIFFDictionary] = tiff
        return properties
    }

    private static func opaqueImage(_ image: CGImage, orientation: Int) -> CGImage? {
        let colorSpace: CGColorSpace
        if let sourceSpace = image.colorSpace, sourceSpace.model == .rgb {
            colorSpace = sourceSpace
        } else {
            guard let standardSpace = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
            colorSpace = standardSpace
        }
        let orientedImage: CGImage
        if (2...8).contains(orientation) {
            let source = CIImage(cgImage: image, options: [.colorSpace: colorSpace])
            let transformed = source.oriented(forExifOrientation: Int32(orientation))
            guard let rendered = imageContext.createCGImage(
                transformed, from: transformed.extent, format: .RGBA8, colorSpace: colorSpace
            ) else { return nil }
            orientedImage = rendered
        } else {
            orientedImage = image
        }
        guard let context = CGContext(
            data: nil, width: orientedImage.width, height: orientedImage.height,
            bitsPerComponent: 8, bytesPerRow: 0, space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else { return nil }
        let bounds = CGRect(x: 0, y: 0, width: orientedImage.width, height: orientedImage.height)
        context.setFillColor(red: 1, green: 1, blue: 1, alpha: 1)
        context.fill(bounds)
        context.draw(orientedImage, in: bounds)
        return context.makeImage()
    }

    private static func temporaryFile(in directory: URL) throws -> URL {
        var path = Array(directory.appendingPathComponent(".photoresize-XXXXXX").path.utf8CString)
        let descriptor = mkstemp(&path)
        guard descriptor >= 0 else {
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
        }
        close(descriptor)
        return path.withUnsafeBufferPointer {
            URL(fileURLWithFileSystemRepresentation: $0.baseAddress!, isDirectory: false, relativeTo: nil)
        }
    }

    private static func fileIdentity(_ url: URL) -> String {
        var information = stat()
        let status = url.withUnsafeFileSystemRepresentation { path -> Int32 in
            guard let path = path else { return -1 }
            return stat(path, &information)
        }
        if status == 0 {
            return "\(information.st_dev):\(information.st_ino)"
        }
        return url.path
    }

    private static func matches(_ value: String, _ pattern: String) -> Bool {
        value.range(of: pattern, options: .regularExpression) != nil
    }
}
