#!/bin/bash
set -euo pipefail
export LC_ALL=C.UTF-8
export HOME=/tmp

arch=$1
target=$2
sysroot=$3
libdir=$4
machine=$5
elf_class=$6
package=$7
version=$8
release=$9
shift 9
mode=$1
executable=$2
common=$3
archdir=$4
work=$(mktemp -d)
cd "$work"
mkdir -p staging/{data,icons} rpm
root=/source
if [[ $mode != ready ]]; then
    mkdir source
    tar -C /source --exclude=./.git --exclude=./.godot --exclude=./.gradle -cf - . |
        tar -C source -xf -
    root="$work/source"
    if [[ $mode = source ]]; then
        echo "SDK Аврора: сборка исходников ($arch)"
        (cd "$root"; BUILD_RPM_ARCH="$arch" BUILD_RPM_TARGET="$target" BUILD_RPM_SYSROOT="$sysroot" bash /config/build.sh)
        if [[ -n $archdir ]]; then
            root="$root/$archdir"
        fi
    else
        (cd "$root"; bash /config/godot.sh "$arch" "$work")
    fi
fi

binary="$root/$executable"
if [[ $mode = godot ]]; then
    binary=staging/executable
fi
if [[ ! -s "$binary" ]]; then
    printf 'Исполняемый файл отсутствует: %s\n' "$executable" >&2
    exit 1
fi
echo "SDK Аврора: проверка ELF и подготовка файлов"
read -r -a header <<< "$(od -An -v -t u1 -N 20 "$binary" | tr '\n' ' ')"
if [[ ${header[*]:0:6} != "127 69 76 70 $elf_class 1" || ${header[18]:-} != "$machine" || ${header[19]:-} != 0 ]]; then
    printf 'Ожидался ELF для %s. Проверьте платформу и архитектуру файла %s.\n' "$arch" "$executable" >&2
    exit 1
fi
if [[ $mode != godot ]]; then
    install -m 755 "$binary" staging/executable
fi
while IFS=$'\t' read -r src dest; do
    if [[ ! -e "$root/$src" ]]; then
        printf 'Файл или папка отсутствует: %s\n' "$src" >&2
        exit 1
    fi
    mkdir -p "staging/data/$(dirname -- "$dest")"
    cp -aL -- "$root/$src" "staging/data/$dest"
done < /config/files.tsv
cp /config/*.png staging/icons/
cp "/config/$package.desktop" staging/

if [[ $common = yes ]]; then
    mkdir -p staging/data/{lib,licenses}
    for library in libfreetype.so.6 libxkbcommon.so.0; do
        install -m 644 "$sysroot$libdir/$library" "staging/data/lib/$library"
    done
    cp -aL "$sysroot"/usr/share/licenses/{freetype,libxkbcommon}-* staging/data/licenses/
    if ! command -v patchelf >/dev/null; then
        curl --fail --location --silent --show-error --connect-timeout 15 --max-time 120 --retry 2 \
            --output patchelf.tar.gz https://github.com/NixOS/patchelf/releases/download/0.18.0/patchelf-0.18.0-x86_64.tar.gz
        printf '%s  %s\n' ce84f2447fb7a8679e58bc54a20dc2b01b37b5802e12c57eece772a6f14bf3f0 patchelf.tar.gz |
            sha256sum --check --quiet
        tar -xOzf patchelf.tar.gz ./bin/patchelf > patchelf
        chmod 755 patchelf
        export PATH="$work:$PATH"
    fi
    patchelf --force-rpath --set-rpath "/usr/share/$package/lib" staging/executable
fi

find staging/data -type d -exec chmod 755 {} +
find staging/data -type f -exec chmod 644 {} +
sed "s|@STAGING@|$work/staging|g" /config/package.spec > "rpm/$package.spec"
echo "SDK Аврора: apptool build ($target)"
apptool build -s "rpm/$package.spec" "--$target" --nosign --novalidate
name="$package-$version-$release.$arch.rpm"
rpm="RPMS/$name"
test -s "$rpm" || { echo "Spec должен создать RPM с именем $name"; exit 1; }
test "$(rpm -qp --qf '%{NAME} %{VERSION} %{RELEASE} %{ARCH}' "$rpm")" = "$package $version $release $arch"
echo "SDK Аврора: подпись Regular и проверка"
key=/etc/keys/public/developer-key-release.pem
cert=/etc/keys/public/developer-regular-release-cert.pem
ca=/etc/keys/packages/ca.pem
if [[ -s /config/regular_key.pem && -s /config/regular_cert.pem ]]; then
    key=/config/regular_key.pem
    cert=/config/regular_cert.pem
fi
if [[ -s /config/rootcacert-omp.pem ]]; then
    ca=/config/rootcacert-omp.pem
fi
printf '\n' | apptool sign --key "$key" --cert "$cert" "$rpm"
rpm-validator -p regular "$rpm"
rpmsign-external verify --root-cert "$ca" "$rpm"
rpm -qpl "$rpm"
install -m 644 "$rpm" "/output/$name"
