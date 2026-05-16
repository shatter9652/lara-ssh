#!/bin/bash
set -euo pipefail

rm -rf build/
mkdir -p build

# Optionally download bootstraps if they don't exist (for offline builds, GitHub Actions can cache these)
DOP_RES_DIR="$PWD/Dopamine/Application/Dopamine/Resources"
if [ -d "$DOP_RES_DIR" ]; then
  if [ ! -f "$DOP_RES_DIR/bootstrap_1800.tar.zst" ] || [ ! -f "$DOP_RES_DIR/bootstrap_1900.tar.zst" ]; then
    echo "Bootstraps not found. Attempting to download..."
    if [ -f "$DOP_RES_DIR/download_bootstraps.sh" ]; then
      (cd "$DOP_RES_DIR" && bash download_bootstraps.sh) || echo "Warning: Bootstrap download failed (offline or network issue). Continuing without bootstraps."
    fi
  else
    echo "Bootstraps already present."
  fi
fi

echo "Build Started!"
echo

xcodebuild \
  -project lara.xcodeproj \
  -scheme lara \
  -configuration Debug \
  -sdk iphoneos \
  -arch arm64e \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  CODE_SIGN_ENTITLEMENTS="Config/lara.entitlements" \
  archive \
  -archivePath "$PWD/build/lara.xcarchive" 2>&1 | xcpretty

APP_PATH="$PWD/build/lara.xcarchive/Products/Applications/lara.app"
if [ ! -d "$APP_PATH" ]; then
  echo "Missing app at $APP_PATH"
  exit 1
fi
rm -rf "$PWD/build/Payload"
mkdir -p "$PWD/build/Payload"
cp -R "$APP_PATH" "$PWD/build/Payload/"

plutil -replace UIFileSharingEnabled -bool YES "$PWD/build/Payload/lara.app/Info.plist"

# Verify that bundled helpers from repo `var/jb` were copied into the app bundle.
echo "Checking for bundled helpers in app bundle..."
BUNDLED_JB="$PWD/build/Payload/lara.app/var/jb"
if [ -d "$BUNDLED_JB" ]; then
  echo "Found bundled var/jb in app bundle:" 
  if [ -d "$BUNDLED_JB/usr/sbin" ]; then
    echo "Contents of var/jb/usr/sbin:"
    find "$BUNDLED_JB/usr/sbin" -maxdepth 1 -type f -print || true
  else
    echo "Note: var/jb exists but usr/sbin/ is missing"
  fi
  # Ensure common helpers are executable inside the bundle
  chmod +x "$BUNDLED_JB/usr/sbin/frida-server" "$BUNDLED_JB/usr/sbin/sshd" "$BUNDLED_JB/usr/sbin/dropbear" 2>/dev/null || true
  # Try to sign bundled helpers so they can be executed on-device.
  if command -v ldid >/dev/null 2>&1; then
    echo "Signing bundled helper binaries with ldid..."
    for hf in "$BUNDLED_JB/usr/sbin/frida-server" "$BUNDLED_JB/usr/sbin/sshd" "$BUNDLED_JB/usr/sbin/dropbear"; do
      if [ -f "$hf" ]; then
        echo "Signing $hf"
        ldid -SConfig/lara.entitlements "$hf" || true
      fi
    done
  else
    echo "Warning: ldid not found; helper binaries will not be signed. Install ldid and rerun build to sign them."
  fi
else
  echo "Warning: var/jb not found in app bundle. Helpers will not be detected at runtime."
fi

  # Also include Dopamine resources if present in the repo so the app can access them at runtime
  DOP_RES_SRC="$PWD/Dopamine/Application/Dopamine/Resources"
  if [ -d "$DOP_RES_SRC" ]; then
    echo "Copying Dopamine resources into app bundle..."
    mkdir -p "$PWD/build/Payload/lara.app/Dopamine/Application/Dopamine/Resources"
    ditto "$DOP_RES_SRC" "$PWD/build/Payload/lara.app/Dopamine/Application/Dopamine/Resources" || true
    echo "Dopamine resources copied."
  else
    echo "No Dopamine resources found at $DOP_RES_SRC"
  fi

if ! command -v ldid >/dev/null 2>&1; then
  echo "ERROR: ldid not installed. Install with: brew install ldid" >&2
  exit 1
fi
ldid -SConfig/lara.entitlements "$PWD/build/Payload/lara.app/lara"
(cd "$PWD/build" && /usr/bin/zip -qry lara.ipa Payload)

echo
echo "build successful!"
echo "ipa at: build/lara.ipa"
exit 0
