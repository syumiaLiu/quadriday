#!/bin/sh

set -eu

app_root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd -P)
bundle="$app_root/.build/Quadriday.app"
contents="$bundle/Contents"
icon_source="$app_root/Resources/AppIcon-1024.png"
icon_work=$(mktemp -d "${TMPDIR:-/tmp}/quadriday-icon.XXXXXX")
iconset="$icon_work/AppIcon.iconset"
generated_icon="$icon_work/AppIcon.icns"

cleanup() {
    rm -rf -- "$icon_work"
}
trap cleanup EXIT INT TERM

export DEVELOPER_DIR=${DEVELOPER_DIR:-/Library/Developer/CommandLineTools}

cd "$app_root"
swift build -c release

rm -rf -- "$bundle"
mkdir -p "$contents/MacOS" "$contents/Resources" "$iconset"
cp "$app_root/.build/release/Quadriday" "$contents/MacOS/Quadriday"
cp "$app_root/Resources/Info.plist" "$contents/Info.plist"

for localization in en zh-Hans; do
    ditto \
        "$app_root/Sources/Quadriday/Resources/$localization.lproj" \
        "$contents/Resources/$localization.lproj"
done

sips -z 16 16 "$icon_source" --out "$iconset/icon_16x16.png" >/dev/null
sips -z 32 32 "$icon_source" --out "$iconset/icon_16x16@2x.png" >/dev/null
sips -z 32 32 "$icon_source" --out "$iconset/icon_32x32.png" >/dev/null
sips -z 64 64 "$icon_source" --out "$iconset/icon_32x32@2x.png" >/dev/null
sips -z 128 128 "$icon_source" --out "$iconset/icon_128x128.png" >/dev/null
sips -z 256 256 "$icon_source" --out "$iconset/icon_128x128@2x.png" >/dev/null
sips -z 256 256 "$icon_source" --out "$iconset/icon_256x256.png" >/dev/null
sips -z 512 512 "$icon_source" --out "$iconset/icon_256x256@2x.png" >/dev/null
sips -z 512 512 "$icon_source" --out "$iconset/icon_512x512.png" >/dev/null
sips -z 1024 1024 "$icon_source" --out "$iconset/icon_512x512@2x.png" >/dev/null
iconutil -c icns -o "$generated_icon" "$iconset"
ditto "$generated_icon" "$contents/Resources/AppIcon.icns"

plutil -lint "$contents/Info.plist"
codesign --force --sign - "$bundle"
codesign --verify --strict --verbose=2 "$bundle"

echo "$bundle"
if [ -n "${QUADRIDAY_HOME:-}" ]; then
    open --env "QUADRIDAY_HOME=$QUADRIDAY_HOME" "$bundle"
elif [ -n "${FOURQ_PROTOTYPE_HOME:-}" ]; then
    open --env "FOURQ_PROTOTYPE_HOME=$FOURQ_PROTOTYPE_HOME" "$bundle"
else
    open "$bundle"
fi
