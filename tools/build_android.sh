#!/bin/bash
# Builds a test APK. Needs: GODOT (path to Godot 4.7.2 with export templates),
# ANDROID_HOME (Android SDK with build-tools) and JAVA_HOME (JDK 17 or newer).
set -e
cd "$(dirname "$0")/.."
: "${GODOT:?}" "${ANDROID_HOME:?}" "${JAVA_HOME:?}"
C="${XDG_CONFIG_HOME:-$HOME/.config}/godot"; mkdir -p "$C" build
touch build/.gdignore   # keeps old builds and previews out of the game
F="$C/editor_settings-4.7.tres"
[ -f "$F" ] || printf '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n' > "$F"
sed -i '/^export\/android\/\(java\|android\)_sdk_path/d' "$F"
printf 'export/android/java_sdk_path = "%s"\nexport/android/android_sdk_path = "%s"\n' "$JAVA_HOME" "$ANDROID_HOME" >> "$F"
export GODOT_ANDROID_KEYSTORE_DEBUG_PATH="$PWD/android/debug.keystore"
export GODOT_ANDROID_KEYSTORE_DEBUG_USER=androiddebugkey GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD=android
"$GODOT" --headless --path . --export-debug Android build/harbour-town.apk
