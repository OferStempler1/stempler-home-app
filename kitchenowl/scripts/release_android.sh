#!/usr/bin/env bash
# Stempler Home Android releases via Shorebird code push.
#   scripts/release_android.sh patch    # Dart-only change: phones update themselves
#   scripts/release_android.sh release  # native/plugin/Flutter change: new APK to send (bump `version:` in pubspec.yaml first)
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$HOME/.shorebird/bin:$PATH"

# Never build under the original author's id.
grep -q 'applicationId = "com.stempler.home"' android/app/build.gradle.kts \
  || { echo "applicationId is not com.stempler.home, stopping." >&2; exit 1; }
[ -f "$HOME/.stempler-home-keys/key.properties" ] || [ -f android/key.properties ] \
  || { echo "Release key missing (~/.stempler-home-keys/key.properties)." >&2; exit 1; }

# Auth: `shorebird login` once, or an API key in the macOS Keychain as shorebird-token.
if [ -z "${SHOREBIRD_TOKEN:-}" ]; then
  SHOREBIRD_TOKEN=$(security find-generic-password -s shorebird-token -w 2>/dev/null || true)
  export SHOREBIRD_TOKEN
fi

version=$(sed -n 's/^version: *//p' pubspec.yaml)
case "${1:-}" in
  patch)
    # Patches the release whose version matches pubspec.yaml.
    shorebird patch android --release-version="$version" --track=stable ;;
  release)
    shorebird release android --artifact apk
    out="$HOME/Downloads/StemplerHome-$version.apk"
    cp build/app/outputs/flutter-apk/app-release.apk "$out"
    echo "APK to send: $out" ;;
  *) echo "usage: $0 patch|release" >&2; exit 2 ;;
esac
