# PhotoResize for macOS

PhotoResize 2.0 is a native batch image resizer built with SwiftUI, AppKit, ImageIO, Core Image, and Core Graphics. It creates JPEG copies without changing original files. Ukrainian and English interfaces are included.

The deployment target is macOS 12. The interface uses native Liquid Glass controls on macOS 26 and later, with standard native controls on earlier systems. The build produces a universal `arm64` + `x86_64` application. Runtime compatibility with macOS 12 and Intel Macs still requires verification.

## Use

1. Double-click `PhotoResize.app` to open the main window.
2. Use **Add Photos** (`⌘O`), **Add Folder** (`⇧⌘O`), or drag files/folders into the window. Dropping them onto the app's Finder or Dock icon also adds them to the queue.
3. Choose the longest-edge size: `640`, `1024`, `1280`, `1920`, or a positive custom value. Choose JPEG quality: `30`, `40`, `50`, `60`, `70`, `80`, `90`, or `100`.
4. Check the destination and click **Resize** (`⌘↩`). Progress, individual outcomes, and a completion summary appear in the window. **Stop** ends the batch after the current image; completed output remains available.
5. Use **Open Folder** to open the completed batch's destination.

Open **Settings** with `⌘,` to change the language and default size/quality. Existing settings are read from the same `app.photoresize.PhotoResize` UserDefaults domain. Defaults apply at launch or through **Use Default Options**.

## Files and output

- Inputs: `.jpg`, `.jpeg`, `.png`, `.heic`, and `.heif`; output is always `.jpg`.
- Folders expand only to regular files at their first level. Subfolders are not scanned recursively.
- The queue shows unique expanded files. One selected folder can produce many queue entries, so this count is not the number of items selected in Finder. Duplicate inputs and scan issues are reported separately.
- Images retain their proportions. Images already at or below the requested longest-edge size are skipped.
- Orientation is applied to image pixels and the JPEG orientation is normalized. Transparent PNG areas become white. RGB color spaces are retained where supported; other color spaces are converted to sRGB.
- Applicable EXIF, GPS, IPTC, and TIFF metadata are retained, including capture dates, location, author, and captions. Orientation and pixel dimensions are updated for the resized JPEG; the encoder writes its resulting color profile. Format-specific metadata without a JPEG representation is not guaranteed to transfer.
- JPEG quality uses ImageIO's encoder. A value such as `90` does not promise identical bytes or file size to the previous `sips` implementation.

By default, results go into a folder beside `PhotoResize.app`. **Change Folder** selects a different output root for the current session; the `Resize …` subfolder is created inside it.

```text
Resize 640 q90/IMG_001-640-q90.jpg
Resize 1920 q80/IMG_001-1920-q80.jpg
```

Existing output is never overwritten. Inputs with the same base name share the same destination name and later collisions are skipped. Files ending in a generated marker such as `-640-q90`, and generated `Resize 640 q90` folders, are skipped to avoid processing previous output again.

## Build and verification

Requires Apple's Swift tools and a macOS 26 or newer SDK containing the Liquid Glass APIs. No external packages or additional agent skills are installed or required.

Run the following commands **sequentially**, from the repository root:

```bash
./build.sh --check
./build.sh
./test.sh
./package-release.sh
```

`--check` typechecks both architectures before the application build. The app is written to `dist/PhotoResize.app`; release packaging rebuilds it and creates `release/PhotoResize.app.zip`.

The build uses an ad hoc signature for local distribution. It does not provide Developer ID signing or Apple notarization.

Swift typechecking, universal builds, 15 engine test cases (233 assertions), signature/archive checks, and a native UI smoke test have passed on the development Mac. The deployment target and universal binary do not establish runtime testing on macOS 12 or Intel hardware. See [verification results](docs/VERIFICATION.md) and [the changelog](docs/CHANGELOG.md).
