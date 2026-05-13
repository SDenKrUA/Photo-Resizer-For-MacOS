# AGENTS.md

## Project-Specific Rules

- Never start code changes without the user's explicit permission.
- Reading files, inspecting build output, and running non-destructive checks are allowed.
- Before changing behavior, give a clear plan and wait for approval.
- After every code change, update project documentation:
  - what changed;
  - when it changed;
  - why it changed;
  - what was fixed, added, or removed.
- Do not invent behavior. Verify with the source and real commands.
- Keep changes scoped to this app unless the user asks otherwise.
- Prefer preserving the current AppleScript droplet architecture unless there is a clear reason to migrate.
- Do not hard-code one user's home folder, Desktop folder, or test folder into app behavior. The app must work on any Mac from any folder where a user places it.

## Project Summary

PhotoResize is a portable macOS drag-and-drop image resizing droplet. A user can place `PhotoResize.app` in any folder on any Mac, drag images or folders onto it, and receive resized JPEG output in parameter-specific folders beside the app.

## Active Architecture

The active implementation is:

- `Sources/PhotoResize.applescript`: AppleScript droplet UI, settings, localization, Finder selection fallback, and helper invocation.
- `Sources/resize.sh`: real resize engine, path accounting, skip rules, output folder/name generation, localized reports.
- `build.sh`: compiles the AppleScript droplet with `osacompile`, copies `resize.sh`, patches `Info.plist`, and ad-hoc signs the app.

## Portability Contract

- The app must not depend on any specific `/Users/<name>` path.
- The app determines its own folder at runtime through AppleScript `path to me`.
- Output root is the folder containing `PhotoResize.app`.
- Settings are stored through macOS `defaults` under `app.photoresize.PhotoResize`; this is per-user and valid on any Mac.
- Temporary files may use `/tmp` because it is standard macOS temporary storage.

## Build

From the repository root:

```bash
./build.sh
```

Build output:

```text
dist/PhotoResize.app
```

## Deploy Anywhere

Copy the built app to any folder:

```bash
DEST="/path/to/any/folder"
rm -rf "$DEST/PhotoResize.app"
cp -R "dist/PhotoResize.app" "$DEST/PhotoResize.app"
find "$DEST/PhotoResize.app" -print0 | xargs -0 xattr -d com.apple.FinderInfo 2>/dev/null || true
find "$DEST/PhotoResize.app" -print0 | xargs -0 xattr -d 'com.apple.ResourceFork' 2>/dev/null || true
find "$DEST/PhotoResize.app" -print0 | xargs -0 xattr -d 'com.apple.fileprovider.fpfs#P' 2>/dev/null || true
codesign --force --deep --sign - "$DEST/PhotoResize.app" >/dev/null
codesign --verify --deep --strict "$DEST/PhotoResize.app"
```

The extended attribute cleanup matters because Finder, Desktop, iCloud Drive, and some synced folders can add metadata that makes strict codesign verification fail.

## Verification

Run these after changes:

```bash
./build.sh
plutil -lint dist/PhotoResize.app/Contents/Info.plist
codesign --verify --deep --strict dist/PhotoResize.app
```

Test the helper directly with temporary files instead of modifying user images:

```bash
rm -rf /tmp/photoresize-test
mkdir -p /tmp/photoresize-test/app-folder /tmp/photoresize-test/input
cp -R dist/PhotoResize.app /tmp/photoresize-test/app-folder/PhotoResize.app
/usr/bin/sips -s format png /System/Library/CoreServices/DefaultDesktop.heic --out /tmp/photoresize-test/input/sample.png >/dev/null 2>&1 || true
find /tmp/photoresize-test/input -maxdepth 1 -type f > /tmp/photoresize-test/items.txt
/tmp/photoresize-test/app-folder/PhotoResize.app/Contents/Resources/resize.sh 1024 --quality 80 --language uk --output-root /tmp/photoresize-test/app-folder --list /tmp/photoresize-test/items.txt
```

## Current Behavior Contract

- Double-clicking `PhotoResize.app` opens settings.
- Dragging files/folders onto `PhotoResize.app` starts resize flow.
- The user still chooses size and JPEG quality each resize run.
- Settings only control language and default preselected values.
- Settings are stored in macOS defaults under:

```text
app.photoresize.PhotoResize
```

Keys:

```text
language
defaultSize
defaultQuality
```

- Output is written next to the app, not next to source files.
- Output folder format:

```text
Resize {size} q{quality}
```

- Output filename format:

```text
original-name-{size}-q{quality}.jpg
```

- Existing exact output is skipped, not duplicated.
- Already resized files matching `-[number]-q[number]` before the extension are skipped.
- Folders named like `Resize 640 q90` are skipped when dropped.
- Only top-level files in dropped folders are processed.
- Supported input extensions:

```text
jpg, jpeg, png, heic, heif
```

## Known macOS Quirks

- Finder may pass fewer dropped files than are visibly selected. The droplet compares drop count with current Finder selection and uses Finder selection if it is larger.
- macOS may ask permission for PhotoResize to control Finder. This is needed for the selection fallback.
- AppleScript `display dialog` supports at most three buttons. Use `choose from list` for multi-option choices.
- `sips` is used for resizing/conversion. Output is always JPEG.

## GitHub Hygiene

- Do not commit `dist/`, `release/`, `.DS_Store`, or generated `.app` bundles.
- Publish ready-to-use apps as zipped release artifacts, not as committed build output.
- Before publishing, run:

```bash
rg -n -i "/Users/|secret|token|password|api_key|private_key" .
```
