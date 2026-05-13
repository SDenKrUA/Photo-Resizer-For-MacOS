# Changelog

## 2026-05-12

- Prepared the project for public GitHub publishing.
- Replaced the personal bundle/defaults identifier with `app.photoresize.PhotoResize`.
- Removed the unused Swift prototype source from the active source tree.
- Added `.gitignore` for macOS metadata, build output, and release artifacts.
- Added `package-release.sh` to create `release/PhotoResize.app.zip` for GitHub Releases.
- Updated release packaging to use `zip -r -X` and avoid AppleDouble `._*` files in the zip.
- Added publishing hygiene notes and sanitization commands to docs.
- Updated documentation to describe PhotoResize as a portable app that can run from any folder on any Mac.
- Replaced hard-coded local path examples in agent/release/testing docs with repository-relative and generic destination paths.
- Clarified that Desktop paths are only local testing context, not app requirements.
- Added `AGENTS.md` with project-specific rules, build/deploy commands, verification steps, current behavior contract, and macOS quirks.
- Added `docs/ARCHITECTURE.md` describing the active AppleScript droplet plus shell helper architecture.
- Added `docs/TESTING.md` with smoke tests, localization checks, duplicate-path checks, existing-output checks, and manual UI test guidance.
- Added `docs/RELEASE.md` with build verification and portable deployment steps for any destination folder.
- Added `docs/CHANGELOG_NOTES.md` with project origin, major decisions, and user preferences for future agents.
- Updated `README.md` to point to the new documentation and clarify the active AppleScript plus shell helper implementation.

## 2026-05-11

- Created the initial macOS PhotoResize project.
- Added a native Swift/AppKit drag-and-drop app.
- Added size selection: 640, 1024, 1280, 1920, and custom size.
- Added JPEG output generation through macOS `sips`.
- Added support for JPG, JPEG, PNG, and HEIC input files.
- Added top-level folder processing without recursive subfolder traversal.
- Added protection against overwriting existing output files by adding numeric suffixes.
- Added skip behavior for images already smaller than or equal to the selected target size.
- Added build script and project documentation.
- Added ad-hoc app signing in the build script so macOS can launch the bundle more cleanly.
- Increased the startup wait for dropped-file Apple Events to avoid showing the no-files message too early.
- Fixed Finder drag-and-drop/open support by explicitly declaring JPEG, PNG, HEIC, HEIF, and folder document types in `Info.plist`.
- Added HEIF to the supported input extension list.
- Rebuilt the application as a true AppleScript droplet to avoid Finder rejecting dropped PNG files before the resize logic runs.
- Moved resize work into `Sources/resize.sh` so the same helper can be tested directly and used by the droplet.
- Copied the rebuilt app to a local Finder test folder.
- Tested resizing two PNG screenshots in a local Finder test folder to 640 px output JPEG files.
- Replaced the size dialog's six-button layout with a list chooser because AppleScript dialogs allow a maximum of three buttons.
- Set JPEG output quality to 95 to reduce visible compression artifacts.
- Changed dropped-item forwarding to use a temporary path list file, improving multi-file drops and Cyrillic/space-containing paths.
- Added the received dropped-item count to the completion dialog.
- Added a Finder selection fallback: when macOS passes only one dropped item, PhotoResize reads the active Finder selection and processes all selected items.
- Expanded the completion dialog with drop count, Finder selection count, and processing count.
- Added JPEG quality selection: 85, 95, and 100.
- Shortened the completion dialog by removing debug-only drop/Finder selection counts.
- Added JPEG quality options 75, 65, 55, and 45.
- Changed output location to a parameter-specific folder beside `PhotoResize.app`, for example `Resize 640 q45`.
- Changed output filenames to keep the original base name inside the resize folder, using numeric suffixes only for duplicates.
- Added size and quality markers back into output filenames, for example `name-640-q45.jpg`.
- Added detection and reporting for already-resized files, which are skipped instead of being processed again.
- Removed duplicate output suffixes such as `-2`; if the exact target output already exists, the input is skipped and reported as already existing.
- Updated Finder selection fallback to run whenever Finder has more selected items than the drop event passed, fixing cases where three selected files produced only two outputs.
- Added a concise `Обрано` count to the completion dialog.
- Moved the final selected-item count into the resize helper so the report reflects the paths that were actually processed.
- Added duplicate-path detection and an `Не оброблено без причини` safety line when selected and accounted item counts do not match.
- Fixed the duplicate-path accounting code for macOS bash with `set -u`.
- Added Ukrainian/English localization for dialogs, settings, and resize reports.
- Added a settings flow on double-click for language, default size, default JPEG quality, and reset.
- Changed JPEG quality choices to 30, 40, 50, 60, 70, 80, 90, and 100.
- Default size and quality are stored in macOS preferences and only changed from settings.
