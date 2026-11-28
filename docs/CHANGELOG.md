# Changelog

## 2.0 — 2026-11-28

Approved migration from the AppleScript droplet and shell/`sips` helper to a native macOS application, to provide a persistent batch workflow and system Liquid Glass controls.

- Added a SwiftUI interface with AppKit file selection, Finder/Dock document opening, toolbar, Settings (`⌘,`), and Ukrainian/English text. Double-click now opens the main window.
- Added a file queue, thumbnails, editable size/JPEG quality, destination selection, progress, cancellation between images, per-file outcomes, duplicate reporting, and scan issues. Queue counts describe unique expanded files rather than root selections.
- Replaced shell image processing with ImageIO/Core Graphics. Preserved first-level folder scanning, no upscaling, original files, output naming, and skip-on-existing behavior; protected final output creation from overwrites.
- Applied orientation to pixels, flattened transparency onto white, retained supported RGB color spaces, and converted other color spaces to sRGB. Retained applicable EXIF/GPS/IPTC/TIFF metadata to preserve the old processor's behavior, with normalized orientation and updated pixel dimensions. ImageIO quality settings do not promise byte parity with `sips`.
- Retained `app.photoresize.PhotoResize` and existing language/default-size/default-quality preferences. Output defaults beside the app, with a session-level **Change Folder** override.
- Set the deployment target to macOS 12, with Liquid Glass on macOS 26+ and native fallback controls earlier. Added universal `arm64` + `x86_64` build configuration and an app icon.
- Removed the AppleScript dialog workflow, temporary path-list transport, and Finder selection/automation fallback. No external packages or additional skills were installed.
- Updated build, test, packaging, and usage documentation. Builds use ad hoc signing; Developer ID signing and notarization are not configured.

### Verification

- Passed sequential Swift typecheck, universal app build, and engine tests: 15 cases / 233 assertions. Release packaging, ZIP integrity, extracted-app signature verification and launch also passed.
- Native UI verified: file selection, Ukrainian/English switching (restored to Ukrainian), per-file outcomes, correct totals, invalid-size validation, scrolling options, and opening the completed batch's folder after changing options.
- Tested the owner's five real photos: 20 matrix conversions and 20 protected repeat skips, plus five successful exports through the portable app. SHA-256 verified that all 16 pre-existing files remained unchanged. Open Folder now remains available after a run that only finds existing results.
- Fixed an initial launch failure by using the application's standard UserDefaults domain instead of creating a suite with its own bundle identifier. Corrected Retina icon raster sizes and a case-insensitive filename collision in test fixtures.
- macOS 12 and Intel runtime compatibility remain untested; physical drag gestures and accessibility appearance settings have not been exercised. See [verification details](VERIFICATION.md) for evidence and limits.
