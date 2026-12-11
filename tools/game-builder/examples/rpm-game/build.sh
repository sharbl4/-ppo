#!/bin/bash
# SPDX-License-Identifier: MIT
set -euo pipefail

if [[ -n $BUILD_RPM_SYSROOT ]]; then
    compiler="${BUILD_RPM_SYSROOT%/sys-root}"
    compiler="${compiler##*/}-g++"
    export PKG_CONFIG_SYSROOT_DIR="$BUILD_RPM_SYSROOT"
    export PKG_CONFIG_LIBDIR="$BUILD_RPM_SYSROOT/usr/lib/pkgconfig:$BUILD_RPM_SYSROOT/usr/share/pkgconfig"
else
    compiler=x86_64-meego-linux-gnu-g++
fi
mkdir -p build
"$compiler" -std=c++17 -O2 -fPIC main.cpp -o build/target-game $(pkg-config --cflags --libs Qt5Gui)
