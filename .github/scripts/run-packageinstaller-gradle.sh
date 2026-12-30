#!/usr/bin/env bash
set -euo pipefail

# Use the upstream build as-is unless Gradle reports a pruned Miuix snapshot.
log=$(mktemp)
trap 'rm -f "$log"' EXIT
if ./gradlew "$@" 2>&1 | tee "$log"; then
  exit 0
else
  status=$?
fi

catalog=gradle/libs.versions.toml
if [[ ! -f "$catalog" ]]; then
  exit "$status"
fi
version=$(sed -nE 's/^[[:space:]]*miuix[[:space:]]*=[[:space:]]*"([^"]+)".*/\1/p' "$catalog")
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+-([0-9a-f]{7,40})-SNAPSHOT$ ]]; then
  exit "$status"
fi
revision=${BASH_REMATCH[1]}
if ! grep -F 'Could not find top.yukonga.miuix.kmp:miuix-' "$log" | grep -F ":$version." >/dev/null; then
  exit "$status"
fi

# Miuix keeps only recent snapshots. Recreate the exact Android and KMP
# publications for InstallerX's existing mavenLocal() repository.
echo "::notice::Rebuilding missing Miuix $version from the official main branch"
(
  unset GITHUB_TOKEN GH_TOKEN
  source_dir=$(mktemp -d)
  git clone --quiet --single-branch --branch main --no-tags --no-checkout \
    https://github.com/compose-miuix-ui/miuix.git "$source_dir"
  cd "$source_dir"
  commit=$(git rev-parse --verify "${revision}^{commit}")
  git merge-base --is-ancestor "$commit" origin/main
  git switch --quiet --detach "$commit"

  # The publication version uses git rev-parse --short HEAD.
  git config core.abbrev "${#revision}"
  if [[ "$(git rev-parse --short HEAD)" != "$revision" ]]; then
    echo "::error::Cannot reproduce Miuix revision $revision"
    exit 1
  fi
  echo "Building Miuix at $commit"
  if [[ -n "${JAVA_HOME_21_X64:-}" ]]; then
    export JAVA_HOME="$JAVA_HOME_21_X64"
  fi
  bash ./gradlew --no-daemon --no-configuration-cache \
    publishKotlinMultiplatformPublicationToMavenLocal publishAndroidPublicationToMavenLocal
)

./gradlew "$@"
