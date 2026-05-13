# Release And Deployment

PhotoResize is portable. A user can copy `PhotoResize.app` to any folder on any Mac and use it there. Output folders are created beside the app at runtime.

## Build

From the repository root:

```bash
./build.sh
```

## Verify Build

```bash
plutil -lint dist/PhotoResize.app/Contents/Info.plist
codesign --verify --deep --strict dist/PhotoResize.app
```

## Deploy To Any Folder

```bash
DEST="/path/to/any/folder"
rm -rf "$DEST/PhotoResize.app"
cp -R "dist/PhotoResize.app" "$DEST/PhotoResize.app"
find "$DEST/PhotoResize.app" -print0 | xargs -0 xattr -d com.apple.FinderInfo 2>/dev/null || true
find "$DEST/PhotoResize.app" -print0 | xargs -0 xattr -d 'com.apple.ResourceFork' 2>/dev/null || true
find "$DEST/PhotoResize.app" -print0 | xargs -0 xattr -d 'com.apple.fileprovider.fpfs#P' 2>/dev/null || true
codesign --force --deep --sign - "$DEST/PhotoResize.app" >/dev/null
codesign --verify --deep --strict "$DEST/PhotoResize.app"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$DEST/PhotoResize.app"
```

## Notes

- The app is ad-hoc signed, not notarized.
- The app does not require installation in `/Applications`.
- The app must not rely on any one user's home folder.
- The user's settings are not inside the app bundle. They are in macOS defaults under `app.photoresize.PhotoResize`.
- If macOS blocks launch after copying, inspect extended attributes:

```bash
xattr -l "$DEST/PhotoResize.app"
```

## GitHub Release Artifact

Create a zip suitable for GitHub Releases:

```bash
./package-release.sh
```

Output:

```text
release/PhotoResize.app.zip
```

Do not commit `release/` or `dist/`; they are ignored by `.gitignore`.
The packaging script uses `zip -r -X` with `COPYFILE_DISABLE=1` so AppleDouble `._*` metadata files are not included.
