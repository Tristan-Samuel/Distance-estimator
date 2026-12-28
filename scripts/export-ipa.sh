#!/usr/bin/env bash
# Build a signed Distance IPA. The signature stays com.tristansamuel.distance.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"

if [[ "$(uname)" != "Darwin" ]]; then
  echo "export-ipa.sh runs on the Mac that has Xcode." >&2
  exit 1
fi

command -v xcodebuild >/dev/null
command -v xcodegen >/dev/null

xcodegen generate

ARCHIVE="$ROOT/build/Distance.xcarchive"
STAGE="$ROOT/build/ipa-stage"
IPA="$ROOT/build/Distance.ipa"
rm -rf "$ARCHIVE" "$STAGE"
mkdir -p "$ROOT/build"

xcodebuild \
  -project "$ROOT/DistanceEstimator.xcodeproj" \
  -scheme DistanceEstimator \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath "$ARCHIVE" \
  -allowProvisioningUpdates \
  archive

APP=$(find "$ARCHIVE/Products/Applications" -maxdepth 1 -name '*.app' -print -quit)
if [[ -z "${APP}" ]]; then
  echo "Archive did not contain an .app" >&2
  exit 1
fi

mkdir -p "$STAGE/Payload"
cp -R "$APP" "$STAGE/Payload/"
rm -f "$IPA"
( cd "$STAGE" && zip -qry "$IPA" Payload )
echo "Wrote $IPA"
