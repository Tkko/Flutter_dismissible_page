#!/usr/bin/env bash

# Records the demos of the README as animated WebP, in example/media.
#
# Usage: record_demos.sh [name...]
#
# Without a name it records all of them: maps video music stories photos today
# share. The gestures are in example/tool/record_demos.dart, which records 30
# frames per second.
#
# Nothing but ffmpeg (with libwebp) is needed, also no device: a test renders the
# frames.

set -euo pipefail

cd "$(dirname "$0")/../example"

names=("$@")
if [ ${#names[@]} -eq 0 ]; then
  names=(maps video music stories photos today share)
fi

command -v ffmpeg >/dev/null || { echo "ffmpeg is missing" >&2; exit 1; }
flutter=(flutter)
dart=(dart)
if command -v fvm >/dev/null; then
  flutter=(fvm flutter)
  dart=(fvm dart)
fi

frames="$(mktemp -d)"
trap 'rm -rf "$frames"' EXIT
"${flutter[@]}" pub get >/dev/null
mkdir -p media

record() {
  local name="$1" log="$frames/$1.log"
  if ! RECORD_OUTPUT="$frames" RECORD_ONLY="$name" \
    "${flutter[@]}" test --no-pub tool/record_demos.dart >"$log" 2>&1 ||
    [ ! -s "$frames/$name.mkv" ]; then
    cat "$log" >&2
    echo "$name: failed" >&2
    return 1
  fi
  mkdir "$frames/$name"
  ffmpeg -y -loglevel error -i "$frames/$name.mkv" \
    -vf "scale=320:-2:flags=lanczos,format=yuv420p" -c:v libwebp -q:v 50 \
    -compression_level 6 "$frames/$name/%05d.webp"
  "${dart[@]}" tool/join_webp.dart "$frames/$name" 30 "$frames/$name.webp"
  rm -r "$frames/$name" "$frames/$name.mkv"
  mv "$frames/$name.webp" "media/$name.webp"
  du -h "media/$name.webp"
}

# Four at a time.
failed=0
for ((i = 0; i < ${#names[@]}; i += 4)); do
  jobs=()
  for name in "${names[@]:i:4}"; do
    record "$name" &
    jobs+=($!)
  done
  for job in "${jobs[@]}"; do
    wait "$job" || failed=1
  done
done
exit "$failed"
