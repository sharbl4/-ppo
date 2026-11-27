#!/bin/sh
set -eu

case ${1:-} in
    -h|--help)
        printf '%s\n' 'Usage: sh ci/build_aurora_linux.sh VERSION' \
            'Build signed Aurora OS RPMs for armv7hl, aarch64 and x86_64.'
        exit 0
        ;;
esac
if [ "$#" -ne 1 ] || ! printf '%s\n' "$1" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$'; then
    printf '%s\n' 'Usage: sh ci/build_aurora_linux.sh VERSION (for example 0.1.14)' >&2
    exit 2
fi
version=$1
project=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
if [ ! -f "$project/project.godot" ]; then
    printf '%s\n' 'Extract the pipeline into the Godot project directory (next to project.godot).' >&2
    exit 2
fi
if ! docker info >/dev/null 2>&1; then
    printf '%s\n' 'Docker must be running and accessible to your user.' >&2
    exit 2
fi

out="$project/build/aurora-linux"
mkdir -p "$out"
docker run --rm --platform linux/amd64 --user "$(id -u):$(id -g)" \
    --env HOME=/tmp --volume "$project:/source:ro" --volume "$out:/output" \
    --entrypoint /bin/bash hub.omp.ru/public/sdk-build-tools:5.1.3 -euo pipefail -c '
        version=$1
        work=$(mktemp -d)
        mkdir "$work/project"
        cd /source
        shopt -s dotglob
        tar --exclude=./.git --exclude=./.godot --exclude=./build \
            --exclude=./.godot-appdata --exclude=./Godot --exclude=./android \
            --exclude=./export_templates --exclude=./.apptool -cf - ./* |
            tar -C "$work/project" -xf -
        cd "$work/project"

        sh ci/export_aurora_pck.sh
        sh ci/build_aurora_rpm.sh "$version" arm64
        sh ci/build_aurora_rpm.sh "$version" x64
        sh ci/export_aurora_pck.sh armv7
        sh ci/build_aurora_rpm.sh "$version" arm32

        for arch in aarch64 x86_64 armv7hl; do
            name=ru.shertwg.escapefromomsk-$version-1.$arch.rpm
            rpm_file=build/aurora-ci/$name
            test "$(rpm -qp --qf "%{ARCH}" "$rpm_file")" = "$arch"
        done
        install -m 644 build/aurora-ci/*.rpm /output/
    ' aurora-build "$version"

printf 'Signed RPMs: %s\n' "$out"
