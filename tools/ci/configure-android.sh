#!/usr/bin/env bash
set -euo pipefail
: "${GODOT_VERSION:?}" "${JAVA_HOME:?}" "${ANDROID_HOME:?}" "${RUNNER_TEMP:?}" "${XDG_CONFIG_HOME:?}"
mkdir -p "$XDG_CONFIG_HOME/godot"
# Disposable debug signing only. Never use this key for a store release.
key_path="$RUNNER_TEMP/kaidto-debug.keystore"
keytool -genkeypair -keystore "$key_path" -storepass android -keypass android \
  -alias androiddebugkey -dname 'CN=Android Debug,O=Android,C=US' \
  -keyalg RSA -keysize 2048 -validity 10000 -noprompt
cat > "$XDG_CONFIG_HOME/godot/editor_settings-${GODOT_VERSION}.tres" <<SETTINGS
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$JAVA_HOME"
export/android/android_sdk_path = "$ANDROID_HOME"
export/android/debug_keystore = "$key_path"
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
SETTINGS

# Expose the exact tested source identity in the in-app debug graphics report.
python3 - <<'PYBUILD'
import os
import re
from pathlib import Path
p = Path('project.godot')
s = re.sub(r'^config/version=.*\n', '', p.read_text(), flags=re.MULTILINE)
version = 'debug-' + os.environ['GITHUB_SHA'][:12]
s = s.replace('[application]\n', '[application]\n\nconfig/version="' + version + '"\n', 1)
p.write_text(s)
PYBUILD
