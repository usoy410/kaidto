# Android test builds

After this workflow is merged into main:

1. Open GitHub → **Actions** → **Build Android APK**.
2. Choose **Run workflow**, select `main` (or another branch), then run it.
3. Open the completed run and download **kaidto-android-debug-…** under Artifacts.
4. Extract the ZIP and open `kaidto-debug.apk` on your Android phone. Allow
   installation from that browser/file manager if Android asks.

Artifacts remain available for 14 days. A GitHub login is required to download
Actions artifacts. The artifact also contains a SHA-256 checksum and build info.
These are installable APKs, not Play Store bundles. Launch **Kaidto Debug**.

The workflow pins Godot 4.7 and matching upstream-checksummed export templates,
Java 17 and Android build tools 36.0.0. It uses the game's Compatibility renderer
with Android ETC2/ASTC texture imports enabled,
and includes arm64-v8a and armeabi-v7a for ARM phones. It runs the stamina,
identification, feedback, font/layout and main-menu/checkpoint suites before
exporting, then verifies the APK signature. Diagnostic logs are retained for
seven days, including failed builds. Changes to the workflow, CI helpers or export
preset also trigger a PR build so the pipeline can be checked before merge.

The APK has the separate application ID `com.usoy410.kaidto.debug`. Each run
creates a disposable debug signing key; no repository secrets are required.
Because signatures differ between runs, installing another build may require
uninstalling the old debug app first, which deletes its local saves/settings.
Use a dedicated test install. Production signing with a stable private key and
increasing version codes is a separate release setup; never use this debug key
for Google Play. Keys are neither committed nor included in artifacts.

`export_presets.cfg` excludes raw art masters, documentation, tests, tools and
build output. Runtime resources remain included, including dynamically loaded
scenes. A local export uses the same **Android Debug** preset after installing
matching export templates and configuring Java/Android SDK paths in Godot's
Editor Settings. Export with:

```sh
mkdir -p build/android
godot --headless --path . --export-debug "Android Debug" build/android/kaidto-debug.apk
```

A successful build verifies packaging, not device performance. Check touch
movement, identification dragging, audio, pause/Continue and screen layout on
an actual phone before distributing builds.
