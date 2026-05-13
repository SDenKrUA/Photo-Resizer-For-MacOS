# Architecture

PhotoResize is currently a portable AppleScript droplet with a shell helper.

## Components

### `Sources/PhotoResize.applescript`

Responsibilities:

- `on run`: opens settings when the app is double-clicked.
- `on open droppedItems`: handles drag-and-drop resize flow.
- reads/writes macOS defaults under `app.photoresize.PhotoResize`;
- chooses UI language;
- chooses size and JPEG quality;
- applies Finder selection fallback when Finder passes fewer dropped items than are currently selected;
- writes dropped paths to a temporary list file;
- calls `Contents/Resources/resize.sh`;
- displays the helper's localized report.
- computes the output root from `path to me`, so the app works from any folder.

### `Sources/resize.sh`

Responsibilities:

- parse target size and options;
- read direct paths and/or a `--list` file;
- deduplicate paths;
- skip unsupported files, already-resized files, existing outputs, too-small images, and resize output folders;
- read image dimensions with `sips`;
- resize/convert with `sips`;
- write localized summary reports in Ukrainian or English.

### `build.sh`

Responsibilities:

- remove previous `dist/PhotoResize.app`;
- compile the AppleScript droplet with `osacompile`;
- copy `resize.sh` into `Contents/Resources`;
- set bundle metadata and document type handling through `PlistBuddy`;
- ad-hoc sign the app.

## Data Flow

```text
Finder drag-and-drop from any folder
  -> PhotoResize.applescript on open
  -> settings/defaults read
  -> choose size
  -> choose JPEG quality
  -> collect dropped paths or Finder selection
  -> temporary path list
  -> resize.sh
  -> Resize {size} q{quality}/ beside PhotoResize.app
  -> localized completion dialog
```

## Settings

Stored through `defaults`:

```text
defaults read app.photoresize.PhotoResize
```

Known keys:

```text
language       uk | en
defaultSize    positive integer
defaultQuality 30 | 40 | 50 | 60 | 70 | 80 | 90 | 100
```

Reset:

```bash
defaults delete app.photoresize.PhotoResize
```

## Localization

AppleScript UI strings live in `txt(keyName, appLanguage)` inside `Sources/PhotoResize.applescript`.

Helper report strings live near the final report block in `Sources/resize.sh`.

When adding a new user-facing string, update both languages if relevant.

## Historical Note

The project began with a Swift/AppKit prototype, but the active implementation is now AppleScript plus `resize.sh`. No Swift source is required for the current build.
