#!/usr/bin/env bash
set -euo pipefail

: "${APK_PATH:?APK_PATH is required}"
: "${EXPECTED_SIGNING_CERT_SHA256:?EXPECTED_SIGNING_CERT_SHA256 is required}"

normalize_fingerprint() {
  printf '%s' "$1" | tr -d ':[:space:]' | tr '[:upper:]' '[:lower:]'
}

expected="$(normalize_fingerprint "${EXPECTED_SIGNING_CERT_SHA256}")"
if [[ ! "$expected" =~ ^[0-9a-f]{64}$ ]]; then
  echo "::error::The expected signing certificate fingerprint is invalid."
  exit 1
fi

apksigner="${APKSIGNER:-}"
if [ -z "$apksigner" ]; then
  sdk_root="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
  if [ -n "$sdk_root" ]; then
    apksigner="$(find "$sdk_root/build-tools" -type f -name apksigner -print 2>/dev/null | sort -V | tail -n 1 || true)"
  fi
fi
if [ -z "$apksigner" ]; then
  apksigner="$(command -v apksigner || true)"
fi
if [ -z "$apksigner" ] || [ ! -x "$apksigner" ]; then
  echo "::error::Android apksigner was not found on the runner."
  exit 1
fi

actual_raw="$("$apksigner" verify --print-certs "$APK_PATH" | awk -F': ' '/certificate SHA-256 digest/ && $0 !~ /public key/ {print $NF; exit}')"
actual="$(normalize_fingerprint "$actual_raw")"
if [ "$actual" != "$expected" ]; then
  echo "::error::APK signing certificate does not match the persistent release certificate."
  echo "Expected SHA-256: $expected"
  echo "Actual SHA-256: ${actual:-missing}"
  exit 1
fi

echo "Verified persistent signing certificate for $(basename "$APK_PATH"): $actual"
