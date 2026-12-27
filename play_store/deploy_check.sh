#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "=== To-Do AI Pre-Deployment Verification ==="
echo "[1/4] Backend integration tests..."
(cd "$ROOT/backend" && npm test)

echo "[2/4] Flutter static analysis..."
(cd "$ROOT/mobile" && flutter analyze)

echo "[3/4] Flutter unit & widget tests..."
(cd "$ROOT/mobile" && flutter test)

echo "[4/4] Checking Play Store signing key..."
if [[ -f "$ROOT/mobile/android/key.properties" ]]; then
  echo "Found key.properties — building signed release App Bundle (.aab)..."
  (cd "$ROOT/mobile" && flutter build appbundle --release)
  echo "Bundle ready at: mobile/build/app/outputs/bundle/release/app-release.aab"
else
  echo "NOTE: mobile/android/key.properties not configured yet."
  echo "Copy mobile/android/key.properties.example -> key.properties when ready to sign for Play Store."
fi
echo "=== Verification complete ==="
