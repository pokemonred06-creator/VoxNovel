#!/bin/bash

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUTPUT_DIR="$REPO_DIR/readme_files"
ICON_PATH="$OUTPUT_DIR/logo.icns"
BUILD_ROOT="${TMPDIR:-/tmp}/voxnovel-installer-build"

if ! command -v osacompile >/dev/null 2>&1; then
    echo "osacompile is required to build the macOS installer apps."
    exit 1
fi

if [ ! -f "$ICON_PATH" ]; then
    echo "Missing icon file: $ICON_PATH"
    exit 1
fi

mkdir -p "$BUILD_ROOT"

plist_upsert() {
    local plist_path=$1
    local key=$2
    local type=$3
    local value=$4

    if /usr/libexec/PlistBuddy -c "Print :$key" "$plist_path" >/dev/null 2>&1; then
        /usr/libexec/PlistBuddy -c "Set :$key $value" "$plist_path"
    else
        /usr/libexec/PlistBuddy -c "Add :$key $type $value" "$plist_path"
    fi
}

build_installer() {
    local script_name=$1
    local zip_name=$2
    local bundle_id=$3
    local build_dir="$BUILD_ROOT/$script_name"
    local app_path="$build_dir/VoxNovel Installer.app"
    local apple_script_file="$build_dir/main.applescript"
    local zip_path="$OUTPUT_DIR/$zip_name"

    rm -rf "$build_dir"
    mkdir -p "$build_dir"

    cat > "$apple_script_file" <<EOF
do shell script "osascript -e 'tell application \"Terminal\" to do script \"bash <(curl -s https://raw.githubusercontent.com/DrewThomasson/VoxNovel/main/shell_install_scripts/$script_name)\"'"
EOF

    osacompile -o "$app_path" "$apple_script_file"

    cp "$ICON_PATH" "$app_path/Contents/Resources/logo.icns"
    cp "$ICON_PATH" "$app_path/Contents/Resources/applet.icns"

    plist_upsert "$app_path/Contents/Info.plist" "CFBundleIconFile" "string" "logo.icns"
    plist_upsert "$app_path/Contents/Info.plist" "CFBundleIdentifier" "string" "$bundle_id"
    plist_upsert "$app_path/Contents/Info.plist" "CFBundleName" "string" "VoxNovel Installer"
    plist_upsert "$app_path/Contents/Info.plist" "CFBundleShortVersionString" "string" "1.1"
    plist_upsert "$app_path/Contents/Info.plist" "OSAAppletShowStartupScreen" "bool" "false"

    xattr -cr "$app_path" 2>/dev/null || true

    rm -f "$zip_path"
    (
        cd "$build_dir"
        COPYFILE_DISABLE=1 zip -qry -X "$zip_path" "VoxNovel Installer.app"
    )

    echo "Built $zip_path"
}

build_installer \
    "Apple_silicone_VoxNovel_install.sh" \
    "Apple Silicon VoxNovel Installer.zip" \
    "com.voxnovel.installer.apple-silicon"

build_installer \
    "Intel_Mac_Install_VoxNovel.sh" \
    "Intel Mac VoxNovel Installer.zip" \
    "com.voxnovel.installer.intel-mac"

echo "macOS installer artifacts updated in $OUTPUT_DIR"
