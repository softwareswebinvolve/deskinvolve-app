#!/usr/bin/env bash
# Exports upstream's tool versions from flutter-build.yml to GITHUB_ENV, so an
# upstream merge that bumps them also bumps deskinvolve-build.yml.
set -euo pipefail

for key in VERSION SCITER_RUST_VERSION MAC_RUST_VERSION LLVM_VERSION \
  FLUTTER_VERSION FLUTTER_MACOS_ARM_VERSION VCPKG_COMMIT_ID; do
  value=$(sed -n "s/^  $key: \"\([^\"]*\)\".*/\1/p" .github/workflows/flutter-build.yml)
  if [[ ! "$value" =~ ^[0-9a-f.]+$ ]]; then
    echo "::error::$key not found in flutter-build.yml (got '$value')" >&2
    exit 1
  fi
  echo "$key=$value" | tee -a "$GITHUB_ENV"
done
