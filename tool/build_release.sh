#!/usr/bin/env bash
# Build LabKOT commercial Android artifacts (billing / waiter / kitchen).
# Windows Counter installer: tool/build_windows_counter.ps1 (Windows build PC).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

CHANNEL="${LABKOT_CHANNEL:-production}"
STRICT="${LABKOT_REQUIRE_RELEASE_KEYSTORE:-true}"
DEFINES=(
  "--dart-define=LABKOT_CHANNEL=${CHANNEL}"
  "--dart-define=LABKOT_STRICT_RELEASE=true"
)

if [[ ! -f android/key.properties ]]; then
  echo "Missing android/key.properties — copy android/key.properties.example" >&2
  exit 1
fi

echo "== validate =="
dart run tool/validate_release.dart
flutter test test/commercial_release_test.dart

echo "== billing appbundle =="
flutter build appbundle --flavor billing -t lib/main_billing.dart --release \
  -PLABKOT_REQUIRE_RELEASE_KEYSTORE="${STRICT}" \
  "${DEFINES[@]}"

echo "== waiter apk =="
flutter build apk --flavor waiter -t lib/main.dart --release \
  -PLABKOT_REQUIRE_RELEASE_KEYSTORE="${STRICT}" \
  "${DEFINES[@]}"

echo "== kitchen apk =="
flutter build apk --flavor kitchen -t lib/main_kitchen.dart --release \
  -PLABKOT_REQUIRE_RELEASE_KEYSTORE="${STRICT}" \
  "${DEFINES[@]}"

echo "Done. Artifacts under build/app/outputs/"
