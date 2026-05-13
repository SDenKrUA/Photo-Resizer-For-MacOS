# Maintainer Notes

This file captures project context that is useful for future agents.

## Origin

The user had an old Windows utility named `Photo640.exe`. Static inspection showed it was RealWorld PhotoResize/Picture Resizer style behavior: drag images/folders onto an executable and create resized JPEGs. This macOS project recreates and extends that workflow.

## Major Decisions

- AppleScript droplet was chosen after Finder rejected some file types with the first Swift/AppKit prototype.
- `resize.sh` owns image processing because it is easier to test directly.
- `sips` is used because it is built into macOS.
- Output folders live beside the app so the app can be copied to any folder and used there.
- Exact existing outputs are skipped instead of generating `-2` duplicates.
- Already resized files are skipped based on filename marker `-[size]-q[quality]`.
- Language/default settings are changed only from double-click settings, not during resize.
- Public builds use the neutral bundle/defaults identifier `app.photoresize.PhotoResize`.

## User Preferences

- User wants clear plans before any code/documentation changes.
- User permits reading files freely.
- User prefers real tests and no made-up claims.
- User wants documentation updated after changes.
- User often works on macOS and expects Finder workflows to be tested when relevant.
- The app must remain portable across Macs and folders. Do not add behavior that depends on one local user path.
- Do not publish local build output in Git. Use GitHub Releases with `PhotoResize.app.zip`.
