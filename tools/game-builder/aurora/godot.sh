#!/bin/bash
# Runtime, hashes and feature tags follow ci/export_aurora_pck.sh and ci/build_aurora_rpm.sh.
set -euo pipefail
arch=$1
sdk_work=$2
features=mobile,aurora
case $arch in
    aarch64) template=arm64; hash=5b8702c87a5c4b43a5dc4c84af393e71b6019f81eccbfba90015445039b457c3 ;;
    x86_64) template=x86_64; hash=c32b37dcfff50ee8b54708261a27da6d10d8800efbb39ab7ee0a495e39d8427a ;;
    armv7hl)
        template=arm32
        hash=4b5114ffbe9beb980a3faefb3426018f120af520ec862f608f91b8534cff55d3
        features=mobile,aurora,aurora_armv7
        ;;
    *) exit 2 ;;
esac
fetch() {
    curl --fail --location --silent --show-error --retry 2 --connect-timeout 15 --max-time 180 --output "$2" "$1"
    printf '%s  %s\n' "$3" "$2" | sha256sum --check --quiet
}
echo "SDK Аврора: Godot 4.4.1, шаблон $template, PCK ($features)"
editor=Godot_v4.4.1-stable_linux.x86_64
aurora=https://github.com/savegame/godot/releases/download/4.4.1-auroraos-4
fetch "https://github.com/godotengine/godot/releases/download/4.4.1-stable/$editor.zip" "$sdk_work/editor.zip" \
    d6e382fb531019f85630c1f485a561a0d20c4a2344b6c3847735cfee7da812aa
unzip -p "$sdk_work/editor.zip" "$editor" > "$sdk_work/godot"
chmod 755 "$sdk_work/godot"
fetch "$aurora/godot.auroraos.template_release.$template" "$sdk_work/staging/executable" "$hash"
chmod 755 "$sdk_work/staging/executable"
mkdir -p "$sdk_work/staging/data/licenses"
godot_source=https://raw.githubusercontent.com/savegame/godot/4.4.1-auroraos-4
fetch "$godot_source/LICENSE.txt" "$sdk_work/staging/data/licenses/Godot-LICENSE.txt" \
    b0435e3b3e4e55238f05f4b306f30524a1b2e20147810d436eaa554fa6855c80
fetch "$godot_source/COPYRIGHT.txt" "$sdk_work/staging/data/licenses/Godot-COPYRIGHT.txt" \
    54345b2362747231e34b138b191914b852d44f15443acff17f04a76d86a5c584

touch export_presets.cfg
index=$(awk '
    { sub(/\r$/, "") }
    /^\[preset\.[0-9]+\]$/ { index_text=$0; gsub(/[^0-9]/, "", index_text); present[index_text]=1 }
    END { n=0; while (present[n]) n++; print n }
' export_presets.cfg)
preset="Aurora Game Builder $index"
cat >> export_presets.cfg <<PRESET

[preset.$index]

name="$preset"
platform="Linux"
runnable=false
custom_features="$features"
export_filter="all_resources"
include_filter="*.json"
exclude_filter="build/*,ci/*,rpm/*,certs/*,dist/*,android/*,*.keystore,*.jks,*.p12,*.pfx"
encrypt_pck=false
encrypt_directory=false
script_export_mode=1

[preset.$index.options]

texture_format/s3tc_bptc=false
texture_format/etc2_astc=true
binary_format/architecture="arm64"
PRESET
"$sdk_work/godot" --headless --path . --import
"$sdk_work/godot" --headless --path . --export-pack "$preset" "$sdk_work/staging/data/resources.pck"
test -s "$sdk_work/staging/data/resources.pck"
