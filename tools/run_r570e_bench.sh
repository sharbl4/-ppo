#!/bin/sh
# Run on the phone over SSH as defaultuser with the screen unlocked.
# Usage: sh run_r570e_bench.sh PACK LABEL ROUTES SECONDS [BENCH_FLAGS...]
set -eu
if [ "$#" -lt 4 ]; then
    echo "Usage: $0 PACK LABEL ROUTES SECONDS [BENCH_FLAGS...]" >&2
    exit 2
fi

cd "$(dirname -- "$0")"
bench_dir=$PWD
pack=$1
label=$2
routes=$3
seconds=$4
shift 4

app=/usr/bin/ru.shertwg.escapefromomsk
test -x "$app"
test -r "$pack"
script="${OMSK_BENCH_SCRIPT:-$bench_dir/r570e_release_bench.gd}"
test -r "$script"
[ ! -e "$label.engine.log" ]
export XDG_RUNTIME_DIR="/run/user/$(id -u)"
export WAYLAND_DISPLAY=../../display/wayland-0
export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/dbus/user_bus_socket"
profile="${OMSK_BENCH_PROFILE:-$bench_dir/profile}"
export XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config" XDG_CACHE_HOME="$profile/cache"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
ulimit -c 0

if ! rpm -q ru.shertwg.escapefromomsk > "$label.context.txt" 2>&1; then
    readlink -f "$app" > "$label.context.txt"
fi
sha256sum "$pack" >> "$label.context.txt"
uname -m >> "$label.context.txt"
cat /etc/os-release >> "$label.context.txt"
set -- --fullscreen --rendering-driver opengl3_es --main-pack "$pack" \
    --log-file "$bench_dir/$label.engine.log" --script "$script" \
    -- performance "$routes" "$seconds" r570e fps60 "$@"
if [ "${OMSK_BENCH_DUMMY_AUDIO:-0}" = 1 ]; then
    set -- --audio-driver Dummy "$@"
fi
printf '%s\n' "$@" >> "$label.context.txt"
"$app" "$@" > "$label.console.log" 2>&1 &
pid=$!
trap 'kill "$pid" 2>/dev/null || true' HUP INT TERM
sleep 2
if kill -0 "$pid" 2>/dev/null; then
    busctl --user call org.nemomobile.lipstick /WindowModel local.Lipstick.WindowModel launchProcess s "$app" || true
    busctl --user call org.nemomobile.lipstick /WindowModel local.Lipstick.WindowModel launchProcess s "${app##*/}" || true
fi
result=0
wait "$pid" || result=$?
sed -n 's/^R570E_SAMPLE //p' "$label.console.log" > "$label.jsonl"
exit "$result"
