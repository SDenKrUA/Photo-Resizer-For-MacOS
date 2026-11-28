# PhotoResize 2.0 verification — 2026-11-28

## Environment and scope

Development host: Apple Silicon (`arm64`), macOS 27.2.1; Apple Swift 6.3.2, macOS SDK 26.5. The application compiles in Swift 5 language mode with a macOS 12 deployment target. No third-party dependencies or agent skills were installed.

## Compilation and application build

Checks were sequential: `./build.sh --check` first, then `./build.sh`. Typechecking passed for both `arm64` and `x86_64`; the linked app is universal. Subsequent UI fixes were typechecked again before rebuilding through `./package-release.sh`.

The build validates Info.plist and verifies the ad hoc signature. The final archive passed `unzip -t`; its extracted app passed `codesign --verify --deep --strict`. `lipo -info` confirmed both architectures in the extracted executable. Developer ID signing and notarization are not part of this local build.

## Native image-processing tests

`./test.sh`: **PASS — 15 cases, 233 assertions**. Fixtures are generated in a unique temporary directory and removed afterward.

- JPEG/JPEG uppercase extension, PNG, HEIC and HEIF: valid JPEG output, expected dimensions/proportions, byte-for-byte unchanged source files.
- All eight EXIF orientations match asymmetric pixel fixtures; transparent PNG becomes white JPEG; Display P3 color space survives encoding.
- JPEG and PNG preserve EXIF/ExifAux, GPS, IPTC, TIFF and DPI; metadata dimensions and rotated resolution axes match the JPEG pixels. Non-square DPI keeps the source pixel proportions.
- Smaller/equal images and generated filenames skip without producing output.
- Unicode, spaces, quotes, shell punctuation and newline characters remain literal path components.
- Repeated inputs, basename collisions and simultaneous writers never overwrite an existing result; no temporary files leak.
- Folder discovery remains top-level; duplicate roots, overlaps and hard links are accounted for. Missing items and generated folders produce scan issues.
- Unsupported/corrupt inputs, invalid options, blocked/missing destinations and read-only output directories report failures without changing sources.

The first fixture set used `photo-jpg` and `photo-JPG` stems, which collide on case-insensitive APFS. Indexed fixture names corrected the test itself; no processing workaround was added.

## Native interface and packaged-app smoke test

Verified through the actual SwiftUI/AppKit interface:

- Launch of the built app; native photo selection with three simultaneous files; thumbnails, export and visible corrupt-image diagnostics.
- Settings opened from the toolbar; Ukrainian → English → Ukrainian updates labels. Existing 640 px / 90% defaults were read successfully.
- The final ZIP was extracted into `.build/release-check`. LaunchServices `open -a <extracted app> <fixture folder>` delivered four files to the native open handler. The UI reported exactly **1 created, 2 skipped, 1 error**: a 1024 px PNG, a 512 px PNG, a text file and a broken JPEG.
- Invalid custom size `0` disables Resize and shows a localized validation message. The options panel scrolls while the footer and actions remain visible on the available display.
- With current options changed to an invalid size, Open Folder still opened the last successful batch's `Resize 640 q90` directory, verified in Finder with the expected JPEG.
- With Settings still open, closing the main window and delivering another LaunchServices file-open event restored the main window with four queued files.
- Native Liquid Glass toolbar/action appearance was visually inspected. Technical engine messages shown by the Ukrainian interface were translated.

An initial launch exposed an invalid own-bundle UserDefaults suite; this was fixed at the source by using `UserDefaults.standard`. No launch delay or error suppression was added. An overflowing options panel and incorrect display-dependent icon raster dimensions were corrected before final packaging.

## Metadata compatibility

Synthetic JPEG and PNG fixtures were processed with the previous exact `sips -s format jpeg -s formatOptions 90 -Z 120` conversion. ImageIO inspection confirmed retention of EXIF capture date/comment, GPS coordinates/references, IPTC caption/byline/date and TIFF artist/description, with updated EXIF pixel dimensions. The initial native implementation omitted these dictionaries; metadata retention was corrected before delivery. JPEG orientation is normalized to 1, so metadata dimensions follow the physically rotated output pixels rather than the original raw orientation. An additional test found that ImageIO thumbnail transforms also apply non-square DPI, unlike the old `sips` conversion. Scaling now omits that transform and Core Image applies the EXIF rotation/mirroring separately; all eight orientations are tested.

## Real photos provided by the owner

With explicit permission, tested all five top-level images in `~/Desktop/PhotoResizer`: four PNG screenshots and a portrait JPEG (3213 × 5712). Existing generated folders were excluded by the nonrecursive scan. A SHA-256 manifest covered all 16 pre-existing files, including previous resize outputs; every checksum remained unchanged after the experiment.

Results are isolated in `~/Desktop/PhotoResizer/Native Tests 2026-11-28 0b4da4`:

- Native core matrix: **20 valid JPEGs**, five each at 640/q90, 1024/q40, 1920/q80 and custom 800/q100. All outputs had the expected longer side, proportional dimensions within one pixel and normalized orientation. All five source profiles were Display P3 and the JPEG profiles remained Display P3.
- **20 repeat conversions skipped existing outputs**, with no overwrite.
- Copied the universal app into the test folder and opened the original folder through LaunchServices. The actual SwiftUI interface queued exactly five files and reported **5 created, 0 skipped, 0 errors**. A second run reported **0 created, 5 skipped, 0 errors**.
- The UI run produced five additional JPEGs beside the portable app in `Resize 640 q90`. The matrix's machine-readable dimensions, profiles and file sizes are in `Engine Matrix/verification.json`.
- The repeated-run check exposed that Open Folder was hidden when all outputs already existed. The button now remains available for either newly created or existing results.

The test app was refreshed from the final build after the UI fix. The final repeated UI run showed five existing results and retained the Open Folder button. ZIP integrity and identical SHA-256 executable hashes were checked across the archive, project app and portable copy. A FinderInfo attribute introduced on the reused Desktop test bundle was removed explicitly, after which its strict signature verification passed. Original images and older result folders were not overwritten.

## Remaining runtime coverage

macOS 12–25 fallback UI and Intel execution have not been run on matching systems. The universal executable and availability typecheck establish build coverage, not those runtime results. Physical Finder/Dock drag gestures and in-window dragging were not exercised; native open-event delivery was tested through LaunchServices. Reduce Transparency, Increase Contrast, VoiceOver and dark appearance have not been manually exercised. No Developer ID/notarization or fresh-Mac Gatekeeper acceptance was claimed.
