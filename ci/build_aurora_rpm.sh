#!/bin/sh
set -eu

project=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
package=ru.shertwg.escapefromomsk
version=${1:-0.1.6}
case ${2:-arm64} in
    arm32)
        target=arm32
        arch=armv7hl
        template=arm32
        checksum=4b5114ffbe9beb980a3faefb3426018f120af520ec862f608f91b8534cff55d3
        sysroot=/opt/cross/armv7hl-meego-linux-gnueabi/sys-root
        libdir=/usr/lib
        ;;
    arm64)
        target=arm64
        arch=aarch64
        template=arm64
        checksum=5b8702c87a5c4b43a5dc4c84af393e71b6019f81eccbfba90015445039b457c3
        sysroot=/opt/cross/aarch64-meego-linux-gnu/sys-root
        libdir=/usr/lib
        ;;
    x64)
        target=x64
        arch=x86_64
        template=x86_64
        checksum=c32b37dcfff50ee8b54708261a27da6d10d8800efbb39ab7ee0a495e39d8427a
        sysroot=
        libdir=/usr/lib64
        ;;
    *) printf '%s\n' 'Expected architecture: arm32, arm64 or x64.' >&2; exit 2 ;;
esac
if ! printf '%s\n' "$version" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$'; then
    printf '%s\n' 'Expected an RPM version like 0.1.6.' >&2
    exit 2
fi

test -f "$project/project.godot"
out="$project/build/aurora-ci"
mkdir -p "$out"
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
trap 'exit 1' HUP INT TERM

test -s "$out/game.pck"
cp -- "$out/game.pck" "$work/game.pck"

release=https://github.com/savegame/godot/releases/download/4.4.1-auroraos-4
fetch() {
    curl --fail --location --silent --show-error --retry 3 --output "$2" "$1"
    printf '%s  %s\n' "$3" "$2" | sha256sum --check --quiet
}
fetch "$release/godot.auroraos.template_release.$template" "$work/godot-template" "$checksum"
fetch https://github.com/NixOS/patchelf/releases/download/0.18.0/patchelf-0.18.0-x86_64.tar.gz \
    "$work/patchelf.tar.gz" ce84f2447fb7a8679e58bc54a20dc2b01b37b5802e12c57eece772a6f14bf3f0
tar -xOzf "$work/patchelf.tar.gz" ./bin/patchelf > "$work/patchelf"
chmod 755 "$work/patchelf"

mkdir -p "$work/rpm" "$work/icons" "$work/lib"
cp -- "$project/rpm/$package.desktop" "$work/"
for size in 86 108 128 172; do
    icon="$project/assets/ui/branding/aurora/$size.png"
    if [ ! -f "$icon" ]; then
        icon="$project/icons/$size.png"
    fi
    install -m 644 "$icon" "$work/icons/$size.png"
done

for library in libfreetype.so.6 libxkbcommon.so.0; do
    install -m 644 "$sysroot$libdir/$library" "$work/lib/$library"
done

mkdir "$work/licenses"
godot_source=https://raw.githubusercontent.com/savegame/godot/4.4.1-auroraos-4
fetch "$godot_source/LICENSE.txt" "$work/licenses/Godot-LICENSE.txt" \
    b0435e3b3e4e55238f05f4b306f30524a1b2e20147810d436eaa554fa6855c80
fetch "$godot_source/COPYRIGHT.txt" "$work/licenses/Godot-COPYRIGHT.txt" \
    54345b2362747231e34b138b191914b852d44f15443acff17f04a76d86a5c584
cp -R -- "$sysroot"/usr/share/licenses/freetype-* "$sysroot"/usr/share/licenses/libxkbcommon-* "$work/licenses/"
"$work/patchelf" --force-rpath --set-rpath "/usr/share/$package/lib" "$work/godot-template"
sed -e "s|@STAGING@|$work|g" -e "s|@VERSION@|$version|g" \
    "$project/rpm/$package.spec.in" > "$work/rpm/$package.spec"

cd "$work"
apptool build -s "rpm/$package.spec" "--$target" --nosign --novalidate
rpm="RPMS/$package-$version-1.$arch.rpm"
test -s "$rpm"

key="$project/certs/regular_key.pem"
cert="$project/certs/regular_cert.pem"
if [ ! -f "$key" ] && [ ! -f "$cert" ]; then
    key=/etc/keys/public/developer-key-release.pem
    cert=/etc/keys/public/developer-regular-release-cert.pem
fi
test -s "$key"
test -s "$cert"
printf '\n' | apptool sign --key "$key" --cert "$cert" "$rpm"
rpm-validator -p regular "$rpm"
rpmsign-external dump "$rpm"
root_cert="$project/certs/rootcacert-omp.pem"
if [ ! -s "$root_cert" ]; then
    root_cert=/etc/keys/packages/ca.pem
fi
rpmsign-external verify --root-cert "$root_cert" "$rpm"

install -m 644 "$rpm" "$out/${rpm##*/}"
