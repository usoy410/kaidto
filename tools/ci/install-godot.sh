#!/usr/bin/env bash
set -euo pipefail
: "${GODOT_VERSION:?}" "${RUNNER_TEMP:?}" "${XDG_DATA_HOME:?}" "${GITHUB_PATH:?}"
tool_dir="$RUNNER_TEMP/godot-download"
mkdir -p "$tool_dir"
cd "$tool_dir"
release="https://github.com/godotengine/godot-builds/releases/download/${GODOT_VERSION}-stable"
editor="Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip"
templates="Godot_v${GODOT_VERSION}-stable_export_templates.tpz"
for file in "$editor" "$templates" SHA512-SUMS.txt; do
  curl --fail --location --retry 3 "$release/$file" --output "$file"
done
# Verify exactly the two downloaded archives against the upstream release checksums.
for file in "$editor" "$templates"; do
  awk -v name="$file" '$2 == name || $2 == "*" name { print }' SHA512-SUMS.txt > selected.sha512
  test -s selected.sha512
  sha512sum --check selected.sha512
done
unzip -q "$editor"
mv "Godot_v${GODOT_VERSION}-stable_linux.x86_64" godot
chmod +x godot
printf '%s\n' "$tool_dir" >> "$GITHUB_PATH"
export_dir="$XDG_DATA_HOME/godot/export_templates/${GODOT_VERSION}.stable"
mkdir -p "$export_dir"
unzip -q -j "$templates" templates/android_debug.apk templates/android_release.apk templates/version.txt -d "$export_dir"
./godot --version
