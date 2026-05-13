#!/usr/bin/env bash
set -u

target="${1:-}"
shift || true

if [[ ! "$target" =~ ^[0-9]+$ ]] || [[ "$target" -lt 1 ]]; then
  echo "Некоректний розмір: $target"
  exit 1
fi

list_file=""
quality="90"
language="uk"
output_root=""
paths=()
unique_paths=()

while [[ "$#" -gt 0 ]]; do
  case "$1" in
    --quality)
      shift
      quality="${1:-}"
      if [[ ! "$quality" =~ ^[0-9]+$ ]] || [[ "$quality" -lt 1 || "$quality" -gt 100 ]]; then
        echo "Некоректна якість JPEG: $quality"
        exit 1
      fi
      ;;
    --language)
      shift
      language="${1:-uk}"
      if [[ "$language" != "en" ]]; then
        language="uk"
      fi
      ;;
    --output-root)
      shift
      output_root="${1:-}"
      if [[ -z "$output_root" || ! -d "$output_root" ]]; then
        if [[ "$language" == "en" ]]; then
          echo "Output folder was not found."
        else
          echo "Папку для результатів не знайдено."
        fi
        exit 1
      fi
      ;;
    --list)
      shift
      list_file="${1:-}"
      if [[ -z "$list_file" || ! -f "$list_file" ]]; then
        if [[ "$language" == "en" ]]; then
          echo "Path list file was not found."
        else
          echo "Файл зі списком шляхів не знайдено."
        fi
        exit 1
      fi
      ;;
    *)
      paths+=("$1")
      ;;
  esac
  shift || true
done

if [[ -n "$list_file" ]]; then
  while IFS= read -r path || [[ -n "$path" ]]; do
    [[ -n "$path" ]] && paths+=("$path")
  done < "$list_file"
fi

resized=0
skipped_small=0
skipped_unsupported=0
skipped_resized=0
skipped_existing=0
skipped_duplicate=0
failed=0
errors=()

dedupe_paths() {
  local path seen_match
  for path in "${paths[@]}"; do
    seen_match=0
    if (( ${#unique_paths[@]} > 0 )); then
      for seen in "${unique_paths[@]}"; do
        if [[ "$seen" == "$path" ]]; then
          seen_match=1
          break
        fi
      done
    fi

    if (( seen_match == 1 )); then
      skipped_duplicate=$((skipped_duplicate + 1))
    else
      unique_paths+=("$path")
    fi
  done
}

is_supported() {
  local lower="${1##*.}"
  lower="$(printf '%s' "$lower" | tr '[:upper:]' '[:lower:]')"
  case "$lower" in
    jpg|jpeg|png|heic|heif) return 0 ;;
    *) return 1 ;;
  esac
}

unique_output() {
  local input="$1"
  local base output_dir
  output_dir="$output_root/Resize $target q$quality"
  /bin/mkdir -p "$output_dir"
  base="$(basename "$input")"
  base="${base%.*}"
  printf '%s\n' "$output_dir/$base-$target-q$quality.jpg"
}

is_already_resized() {
  local file="$1"
  local name
  name="$(basename "$file")"
  name="${name%.*}"
  [[ "$name" =~ -[0-9]+-q[0-9]+(-[0-9]+)?$ ]]
}

image_dimension() {
  local key="$1"
  local file="$2"
  /usr/bin/sips -g "$key" "$file" 2>/dev/null | /usr/bin/awk -F': ' -v key="$key" '$1 ~ key { print $2; exit }'
}

process_file() {
  local file="$1"
  if ! is_supported "$file"; then
    skipped_unsupported=$((skipped_unsupported + 1))
    return
  fi

  if is_already_resized "$file"; then
    skipped_resized=$((skipped_resized + 1))
    return
  fi

  local width height longest output error_file
  width="$(image_dimension pixelWidth "$file")"
  height="$(image_dimension pixelHeight "$file")"

  if [[ -z "$width" || -z "$height" ]]; then
    skipped_unsupported=$((skipped_unsupported + 1))
    return
  fi

  if (( width > height )); then
    longest="$width"
  else
    longest="$height"
  fi

  if (( longest <= target )); then
    skipped_small=$((skipped_small + 1))
    return
  fi

  output="$(unique_output "$file")"
  if [[ -e "$output" ]]; then
    skipped_existing=$((skipped_existing + 1))
    return
  fi

  error_file="$(/usr/bin/mktemp)"
  if /usr/bin/sips -s format jpeg -s formatOptions "$quality" -Z "$target" "$file" --out "$output" >/dev/null 2>"$error_file"; then
    resized=$((resized + 1))
  else
    failed=$((failed + 1))
    errors+=("$(basename "$file"): $(cat "$error_file")")
    rm -f "$output"
  fi
  rm -f "$error_file"
}

process_path() {
  local path="$1"
  if [[ -d "$path" ]]; then
    if [[ "$(basename "$path")" =~ ^Resize[[:space:]][0-9]+[[:space:]]q[0-9]+$ ]]; then
      skipped_unsupported=$((skipped_unsupported + 1))
      return
    fi
    while IFS= read -r -d '' child; do
      [[ -f "$child" ]] && process_file "$child"
    done < <(/usr/bin/find "$path" -maxdepth 1 -type f ! -name '.DS_Store' -print0)
  elif [[ -f "$path" ]]; then
    process_file "$path"
  else
    skipped_unsupported=$((skipped_unsupported + 1))
  fi
}

if [[ "${#paths[@]}" -eq 0 ]]; then
  if [[ "$language" == "en" ]]; then
    echo "No files or folders were passed."
  else
    echo "Не передано файлів або папок."
  fi
  exit 1
fi

dedupe_paths

if [[ -z "$output_root" ]]; then
  first_path="${unique_paths[0]}"
  if [[ -d "$first_path" ]]; then
    output_root="$first_path"
  else
    output_root="$(dirname "$first_path")"
  fi
fi

for path in "${unique_paths[@]}"; do
  process_path "$path"
done

accounted=$((resized + skipped_small + skipped_unsupported + skipped_resized + skipped_existing + failed))
unaccounted=$((${#unique_paths[@]} - accounted))
if (( unaccounted < 0 )); then
  unaccounted=0
fi

{
  if [[ "$language" == "en" ]]; then
    echo "Selected: ${#unique_paths[@]}"
    echo "Size: $target px on the longer side"
    echo "JPEG quality: $quality"
    echo "Folder: Resize $target q$quality"
    echo "Created: $resized"
    if (( skipped_small > 0 )); then
      echo "Skipped smaller images: $skipped_small"
    fi
    if (( skipped_resized > 0 )); then
      echo "Skipped already resized: $skipped_resized"
    fi
    if (( skipped_existing > 0 )); then
      echo "Skipped existing outputs: $skipped_existing"
    fi
    if (( skipped_duplicate > 0 )); then
      echo "Skipped duplicates: $skipped_duplicate"
    fi
    if (( skipped_unsupported > 0 )); then
      echo "Unsupported/unreadable: $skipped_unsupported"
    fi
    if (( unaccounted > 0 )); then
      echo "Unaccounted: $unaccounted"
    fi
    echo "Errors: $failed"
  else
    echo "Обрано: ${#unique_paths[@]}"
    echo "Розмір: $target px по довшій стороні"
    echo "Якість JPEG: $quality"
    echo "Папка: Resize $target q$quality"
    echo "Створено: $resized"
    if (( skipped_small > 0 )); then
      echo "Пропущено менших фото: $skipped_small"
    fi
    if (( skipped_resized > 0 )); then
      echo "Пропущено вже зменшених: $skipped_resized"
    fi
    if (( skipped_existing > 0 )); then
      echo "Пропущено вже існуючих: $skipped_existing"
    fi
    if (( skipped_duplicate > 0 )); then
      echo "Пропущено дублікатів: $skipped_duplicate"
    fi
    if (( skipped_unsupported > 0 )); then
      echo "Не підтримано/не прочитано: $skipped_unsupported"
    fi
    if (( unaccounted > 0 )); then
      echo "Не оброблено без причини: $unaccounted"
    fi
    echo "Помилки: $failed"
  fi
  if (( failed > 0 )); then
    printf '%s\n' "${errors[@]:0:5}"
  fi
}
