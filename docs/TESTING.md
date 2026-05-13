# Testing

Use temporary folders for tests. Avoid modifying a user's real image set unless they explicitly ask.

## Build And Verify

```bash
./build.sh
plutil -lint dist/PhotoResize.app/Contents/Info.plist
codesign --verify --deep --strict dist/PhotoResize.app
```

## Create Test Images

Use any local images. For a self-contained smoke test, create simple PNGs with `sips` from a system image when available:

```bash
rm -rf /tmp/photoresize-smoke
mkdir -p /tmp/photoresize-smoke/app-folder /tmp/photoresize-smoke/input
cp -R dist/PhotoResize.app /tmp/photoresize-smoke/app-folder/PhotoResize.app

SOURCE_IMAGE="/System/Library/CoreServices/DefaultDesktop.heic"
if [ -f "$SOURCE_IMAGE" ]; then
  /usr/bin/sips -s format png "$SOURCE_IMAGE" --out /tmp/photoresize-smoke/input/one.png >/dev/null
  cp /tmp/photoresize-smoke/input/one.png /tmp/photoresize-smoke/input/two.png
  cp /tmp/photoresize-smoke/input/one.png /tmp/photoresize-smoke/input/three.png
fi
```

If the system image is unavailable, copy any three `.jpg`, `.png`, `.heic`, or `.heif` files into `/tmp/photoresize-smoke/input`.

## Helper Smoke Test

```bash
find /tmp/photoresize-smoke/input -maxdepth 1 -type f | head -n 3 > /tmp/photoresize-smoke/items.txt
/tmp/photoresize-smoke/app-folder/PhotoResize.app/Contents/Resources/resize.sh 1024 --quality 80 --language uk --output-root /tmp/photoresize-smoke/app-folder --list /tmp/photoresize-smoke/items.txt
```

Expected for three valid images:

```text
Обрано: 3
Розмір: 1024 px по довшій стороні
Якість JPEG: 80
Папка: Resize 1024 q80
Створено: 3
Помилки: 0
```

## English Report Test

```bash
/tmp/photoresize-smoke/app-folder/PhotoResize.app/Contents/Resources/resize.sh 640 --quality 100 --language en --output-root /tmp/photoresize-smoke/app-folder --list /tmp/photoresize-smoke/items.txt
```

Expected:

```text
Selected: 3
Size: 640 px on the longer side
JPEG quality: 100
Folder: Resize 640 q100
Created: 3
Errors: 0
```

## Existing Output Test

Run the same helper command twice with the same size/quality/output root.

Expected on second run:

```text
Створено: 0
Пропущено вже існуючих: N
```

## Already Resized Test

Pass an output file such as:

```text
Resize 640 q90/name-640-q90.jpg
```

Expected:

```text
Створено: 0
Пропущено вже зменшених: 1
```

## Duplicate Path Test

```bash
FIRST_IMAGE="$(find /tmp/photoresize-smoke/input -maxdepth 1 -type f | head -n 1)"
printf '%s\n%s\n' "$FIRST_IMAGE" "$FIRST_IMAGE" > /tmp/photoresize-smoke/dupes.txt
/tmp/photoresize-smoke/app-folder/PhotoResize.app/Contents/Resources/resize.sh 640 --quality 90 --language uk --output-root /tmp/photoresize-smoke/app-folder --list /tmp/photoresize-smoke/dupes.txt
```

Expected:

```text
Пропущено дублікатів: 1
```

## Manual UI Test

1. Copy `PhotoResize.app` to any test folder.
2. Double-click `PhotoResize.app`.
3. Confirm settings opens.
4. Change language to English.
5. Set default size and JPEG quality.
6. Drag several images onto the app.
7. Confirm dialogs use English and default selections are preselected.
8. Confirm outputs are written to `Resize {size} q{quality}` beside the app.

## Sanitization Check Before Publishing

```bash
rg -n -i "/Users/|secret|token|password|api_key|private_key" . --hidden --glob '!dist/**' --glob '!release/**'
```
