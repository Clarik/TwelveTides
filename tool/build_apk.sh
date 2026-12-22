#!/usr/bin/env bash
# Builds, signs and checks build/twelve-tides.apk.
# The signing key lives outside the project, in ~/.config/twelve-tides. Keep a
# copy of that folder: updates only install over an app signed with the same key.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-$HOME/.local/bin/godot}"
SDK="${ANDROID_HOME:-$HOME/Android/Sdk}"
TOOLS="$SDK/build-tools/36.1.0"
KEY="$HOME/.config/twelve-tides"
if [ ! -f "$KEY/release.keystore" ]; then
  (umask 077
  mkdir -p "$KEY"; chmod 700 "$KEY"
  python3 -c 'import secrets; print(secrets.token_urlsafe(24), end="")' > "$KEY/password.txt"
  keytool -genkeypair -keystore "$KEY/release.keystore" -storetype PKCS12 -alias twelvetides \
    -keyalg RSA -keysize 3072 -validity 20000 -dname "CN=Twelve Tides" \
    -storepass:file "$KEY/password.txt" -keypass:file "$KEY/password.txt" 2>/dev/null)
  echo "Made a new signing key in $KEY"
fi
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$KEY/release.keystore"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=twelvetides
GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$(cat "$KEY/password.txt")"; export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
APK=build/twelve-tides.apk
rm -f "$APK" "$APK.idsig"
log="$(mktemp)"; trap 'rm -f "$log"' EXIT
"$GODOT" --headless --path . --export-release Android "$APK" >"$log" 2>&1 || { cat "$log"; exit 1; }
[ -f "$APK" ] || { cat "$log"; echo "No APK was made"; exit 1; }
"$TOOLS/apksigner" verify --verbose "$APK" | grep -E '^Verifie(s|d using v[23] )'
"$TOOLS/zipalign" -c 4 "$APK" && echo "Aligned"
"$TOOLS/aapt" dump badging "$APK" | grep -E "^package|dkVersion|application-label:|native-code|launchable"
echo "Permissions:"; "$TOOLS/aapt" dump permissions "$APK" | grep uses-permission || echo "  none"
if "$TOOLS/aapt" dump permissions "$APK" | grep -q INTERNET; then echo "FAIL: asks for internet"; exit 1; fi
ls -la "$APK"
