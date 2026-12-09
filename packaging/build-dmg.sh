#!/usr/bin/env bash
set -euo pipefail

VERSION="${1:-1.0.0}"
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DIST_DIR="${ROOT_DIR}/dist"
STAGE_DIR="${DIST_DIR}/dmg-stage"
DMG_PATH="${DIST_DIR}/CivicTask-${VERSION}-universal.dmg"

echo "==> Generating Xcode project..."
cd "${ROOT_DIR}"
xcodegen generate

echo "==> Building Universal CivicTaskMac.app (arm64 + x86_64, Release)..."
xcodebuild -project CivicTask.xcodeproj \
  -scheme CivicTaskMac \
  -configuration Release \
  -destination 'generic/platform=macOS' \
  -derivedDataPath "${ROOT_DIR}/.build/dd-release" \
  ARCHS="arm64 x86_64" \
  ONLY_ACTIVE_ARCH=NO \
  MARKETING_VERSION="${VERSION}" \
  ${SIGNING_IDENTITY:+CODE_SIGN_IDENTITY="$SIGNING_IDENTITY"} \
  ${SIGNING_IDENTITY:-CODE_SIGNING_ALLOWED=NO} \
  build

APP_SRC="${ROOT_DIR}/.build/dd-release/Build/Products/Release/CivicTaskMac.app"
rm -rf "${STAGE_DIR}" "${DMG_PATH}"
mkdir -p "${STAGE_DIR}"
cp -R "${APP_SRC}" "${STAGE_DIR}/CivicTask.app"

if [[ -n "${SIGNING_IDENTITY:-}" ]]; then
  echo "==> Codesigning CivicTask.app with Hardened Runtime..."
  codesign --force --deep --options runtime --timestamp \
    --entitlements "${ROOT_DIR}/Config/Entitlements/CivicTaskMac.Debug.entitlements" \
    --sign "${SIGNING_IDENTITY}" "${STAGE_DIR}/CivicTask.app"
fi

ln -s /Applications "${STAGE_DIR}/Applications"

echo "==> Creating DMG at ${DMG_PATH}..."
hdiutil create -volname "CivicTask ${VERSION}" \
  -srcfolder "${STAGE_DIR}" \
  -ov -format UDZO \
  "${DMG_PATH}"

if [[ -n "${NOTARY_PROFILE:-}" ]]; then
  echo "==> Notarizing DMG..."
  xcrun notarytool submit "${DMG_PATH}" --keychain-profile "${NOTARY_PROFILE}" --wait
  xcrun stapler staple "${DMG_PATH}"
fi

shasum -a 256 "${DMG_PATH}" > "${DMG_PATH}.sha256"
cat "${DMG_PATH}.sha256"
echo "==> Done: ${DMG_PATH}"
