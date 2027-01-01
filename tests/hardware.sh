#!/bin/bash
# Run on the A7Z with Weston and the PowerVR driver installed.
set -euo pipefail
check-gpu-runtime --hardware
export XDG_RUNTIME_DIR WAYLAND_DISPLAY=wayland-a733-test
XDG_RUNTIME_DIR=$(mktemp -d)
log=$XDG_RUNTIME_DIR/weston.log
a733-gpu-hw-env weston --backend=headless --renderer=gl --socket="$WAYLAND_DISPLAY" \
    --idle-time=0 --no-config --log="$log" &
pid=$!
cleanup() {
    kill "$pid" 2>/dev/null || true
    wait "$pid" || true
    if [[ -f $log ]]; then
        grep -E 'GL (vendor|renderer)' "$log" || tail -n 20 "$log"
    fi
    rm -rf "$XDG_RUNTIME_DIR"
}
trap cleanup EXIT
for i in {1..100}; do
    [[ -S $XDG_RUNTIME_DIR/$WAYLAND_DISPLAY ]] && break
    kill -0 "$pid" || exit 1
    sleep .1
done
test -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY"
timeout 20 check-gpu-runtime --wayland-hardware
grep -Eq 'GL renderer:.*(PowerVR|BXM|Rogue)' "$log"
