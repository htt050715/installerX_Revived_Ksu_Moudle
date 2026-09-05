#!/usr/bin/env bash
set -euo pipefail

: "${APK_PATH:?APK_PATH is required}"
: "${APP_ID:?APP_ID is required}"
: "${MODULE_VARIANT:?MODULE_VARIANT is required}"
: "${VERSION_TAG:?VERSION_TAG is required}"
: "${CHANNEL:?CHANNEL is required}"

MODULE_ROOT="module-output/${MODULE_VARIANT}"
MODULE_ZIP_NAME="${MODULE_VARIANT}-${VERSION_TAG}-online-${CHANNEL}.zip"
MODULE_ZIP_PATH="module-output/${MODULE_ZIP_NAME}"
VERSION_CODE="$(git rev-list --count HEAD)"

rm -rf "$MODULE_ROOT"
mkdir -p "$MODULE_ROOT/system/priv-app/PackageInstaller/lib"
mkdir -p "$MODULE_ROOT/system/priv-app/PackageInstaller/oat"

cp "$APK_PATH" "$MODULE_ROOT/system/priv-app/PackageInstaller/PackageInstaller.apk"

cat > "$MODULE_ROOT/module.prop" <<EOF
id=${APP_ID}
name=InstallerX Revived
version=${VERSION_TAG}
versionCode=${VERSION_CODE}
author=htt050715
description=InstallerX as the system package installer (${MODULE_VARIANT}, online ${CHANNEL})
EOF

cat > "$MODULE_ROOT/customize.sh" <<'EOF'
SKIPMOUNT=false
PROPFILE=false
POSTFSDATA=false
LATESTARTSERVICE=true

ui_print "- Installing PackageInstaller Replacement..."
ui_print "- Setting permissions..."
set_perm_recursive "$MODPATH/system" 0 0 0755 0644
EOF

cat > "$MODULE_ROOT/service.sh" <<'EOF'
#!/system/bin/sh
rm -rf /data/system/package_cache/*
rm "$0"
EOF

cat > "$MODULE_ROOT/uninstall.sh" <<'EOF'
#!/system/bin/sh
rm -rf /data/system/package_cache/*
EOF

cat > "$MODULE_ROOT/action.sh" <<EOF
#!/system/bin/sh
am start -n ${APP_ID}/com.rosan.installer.ui.activity.SettingsActivity
EOF

chmod 0755 "$MODULE_ROOT/action.sh" \
  "$MODULE_ROOT/customize.sh" \
  "$MODULE_ROOT/service.sh" \
  "$MODULE_ROOT/uninstall.sh"

find "$MODULE_ROOT/system" -type d -exec chmod 0755 {} \;
find "$MODULE_ROOT/system" -type f -exec chmod 0644 {} \;

mkdir -p module-output
(cd "$MODULE_ROOT" && zip -r "../${MODULE_ZIP_NAME}" .)

if [ -n "${GITHUB_OUTPUT:-}" ]; then
  {
    echo "module_path=${MODULE_ZIP_PATH}"
    echo "module_name=${MODULE_ZIP_NAME}"
  } >> "$GITHUB_OUTPUT"
fi
