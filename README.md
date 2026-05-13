# PhotoResize for macOS

PhotoResize.app is a small portable macOS droplet image resizer inspired by the old Windows Photo640.exe workflow.
Place it in any folder on any Mac, drag images onto it, and it creates resized JPEG output beside the app.

## What It Does

- Accepts dropped image files or folders.
- Shows a size chooser: 640, 1024, 1280, 1920, or a custom value.
- Shows a JPEG quality chooser: 30, 40, 50, 60, 70, 80, 90, or 100.
- Supports Ukrainian and English UI/report text.
- Opens settings on double-click, where language, default size, and default JPEG quality can be changed.
- Resizes the longer side of each image to the selected value.
- Keeps image proportions.
- Saves JPEG copies into a result folder next to `PhotoResize.app`.
- Saves JPEG output with the selected quality.
- Does not modify original files.
- Skips images that are already smaller than or equal to the selected size.
- Processes only the top level of dropped folders.

## Supported Input Formats

- `.jpg`
- `.jpeg`
- `.png`
- `.heic`
- `.heif`

Output files are always `.jpg`.
JPEG quality can be selected as `30`, `40`, `50`, `60`, `70`, `80`, `90`, or `100`.

Results are written to a folder beside the app:

```text
Resize 640 q45
Resize 1024 q95
```

## Output Names

Examples:

- `IMG_001.jpg` -> `Resize 640 q95/IMG_001-640-q95.jpg`
- `IMG_001.png` -> `Resize 640 q95/IMG_001-640-q95.jpg`
- if the output already exists, that input is skipped instead of creating a duplicate.

Files that already end with a resize marker such as `-640-q95` are skipped to avoid resizing generated output again.

## Build

```bash
cd /path/to/Resizer
./build.sh
```

The app is created here:

```text
dist/PhotoResize.app
```

## Use

Drag image files or a folder onto:

```text
PhotoResize.app
```

Then choose the target size in the dialog.
Double-click the app to open settings and change language/defaults.

The app is built as an AppleScript droplet so Finder sends dropped files and folders to the `open` handler before the helper script resizes them.
Dropped paths are passed to the helper through a temporary list file so multiple selected files and paths with spaces or Cyrillic characters are handled reliably.
If macOS/Finder passes fewer items than the active Finder selection, the app falls back to the current Finder selection and processes all selected items it can read. macOS may ask for permission to let PhotoResize control Finder.
The helper reports the final selected count and flags duplicates or any unaccounted items so the summary always explains why selected and created counts differ.

## Project Documentation

- `AGENTS.md`: project rules and operational notes for future agents.
- `docs/ARCHITECTURE.md`: active AppleScript droplet and helper architecture.
- `docs/TESTING.md`: build, smoke, localization, duplicate, and manual UI checks.
- `docs/RELEASE.md`: build verification and copying the app to the user's working folder.
- `docs/CHANGELOG_NOTES.md`: historical context and user preferences.

## Maintainer Notes

The active app is built from `Sources/PhotoResize.applescript` and `Sources/resize.sh`.

## Release Package

Create a zipped app for GitHub Releases:

```bash
./package-release.sh
```

Output:

```text
release/PhotoResize.app.zip
```
