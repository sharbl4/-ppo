#!/bin/sh
set -eu

project=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
test -f "$project/project.godot"
features=mobile,aurora
if [ "${1:-}" = armv7 ]; then
    features=mobile,aurora,aurora_armv7
fi
out="$project/build/aurora-ci"
mkdir -p "$out"
work=$(mktemp -d)
presets="$project/export_presets.cfg"
restore_presets() {
    if [ -f "$work/original-presets.cfg" ]; then
        cp -- "$work/original-presets.cfg" "$presets"
    elif [ -f "$work/created-presets" ]; then
        rm -f -- "$presets"
    fi
    rm -rf -- "$work"
}
trap restore_presets EXIT
trap 'exit 1' HUP INT TERM

editor=Godot_v4.4.1-stable_linux.x86_64
url=https://github.com/godotengine/godot/releases/download/4.4.1-stable
curl --fail --location --silent --show-error --retry 3 --output "$work/editor.zip" "$url/$editor.zip"
printf '%s  %s\n' d6e382fb531019f85630c1f485a561a0d20c4a2344b6c3847735cfee7da812aa \
    "$work/editor.zip" | sha256sum --check --quiet
unzip -p "$work/editor.zip" "$editor" > "$work/godot"
chmod 755 "$work/godot"

# Use the next free preset slot in the checkout and restore the file on exit.
if [ -f "$presets" ]; then
    cp -- "$presets" "$work/original-presets.cfg"
else
    touch "$work/created-presets" "$presets"
fi
index=$(awk -F '[.\\]]' '
    { sub(/\r$/, "") }
    /^\[preset\.[0-9]+\]$/ { present[$2]=1 }
    END {
        n=0
        while (present[n]) n++
        print n
    }
' "$presets")
cat >> "$presets" <<PRESET

[preset.$index]

name="Aurora CI PCK"
platform="Linux"
runnable=false
custom_features="$features"
export_filter="all_resources"
include_filter="*.json,assets/fonts/OFL_*.txt,assets/ui/icons/LICENSE*.txt"
exclude_filter="build/*,ci/*,rpm/*,certs/*,music/*"
encrypt_pck=false
encrypt_directory=false
script_export_mode=1

[preset.$index.options]

texture_format/s3tc_bptc=false
texture_format/etc2_astc=true
binary_format/architecture="arm64"
PRESET

"$work/godot" --headless --path "$project" --import
"$work/godot" --headless --path "$project" --export-pack 'Aurora CI PCK' "$work/game.pck"
test -s "$work/game.pck"

install -m 644 "$work/game.pck" "$out/game.pck"
