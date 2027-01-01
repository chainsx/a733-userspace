#!/bin/bash
set -euo pipefail
test "$(dpkg --print-architecture)" = arm64
. /etc/os-release
echo "$PRETTY_NAME"
for type in gpu npu; do
    "a733-$type-env" python3 - "$type" <<'PY'
import ctypes
from pathlib import Path
import sys
root = Path('/usr/lib/aarch64-linux-gnu/a733-' + sys.argv[1])
libraries = [f for f in root.rglob('*.so*') if f.is_file() and not f.is_symlink()]
if not libraries:
    raise SystemExit('Missing runtime')
for f in libraries:
    ctypes.CDLL(str(f))
print(sys.argv[1], len(libraries), 'libraries loaded')
PY
done
check-npu-runtime --container
export XDG_RUNTIME_DIR WAYLAND_DISPLAY=wayland-a733
XDG_RUNTIME_DIR=$(mktemp -d)
weston --backend=headless --renderer=pixman --socket="$WAYLAND_DISPLAY" --idle-time=0 --no-config --log="$XDG_RUNTIME_DIR/weston.log" &
pid=$!
trap 'kill "$pid" 2>/dev/null || true; wait "$pid" || true; rm -rf "$XDG_RUNTIME_DIR"' EXIT
for i in {1..50}; do [[ -S $XDG_RUNTIME_DIR/$WAYLAND_DISPLAY ]] && break; sleep .1; done
test -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY"
timeout 15 check-gpu-runtime --container
# The hardware test must reject a working software context.
if LIBGL_ALWAYS_SOFTWARE=1 timeout 15 a733-gpu-env \
    /usr/lib/aarch64-linux-gnu/a733-gpu/wayland-check --hardware \
    >"$XDG_RUNTIME_DIR/negative.log" 2>&1; then
    echo 'Software renderer passed the hardware check' >&2
    exit 1
fi
grep -q 'strstr(renderer, "PowerVR")' "$XDG_RUNTIME_DIR/negative.log"
a733-nbg-run --self-test
cd "$XDG_RUNTIME_DIR"
printf '[network]\nmodel.nb\n[input]\ninput.dat\n[output]\nresult.dat\n[golden]\ngolden.dat\n' >sample.txt
for file in model.nb input.dat golden.dat; do echo fixture >"$file"; done
a733-vpm-run -s sample.txt -d 0 -l 2 --check
touch result.dat
if a733-vpm-run -s sample.txt --check 2>/dev/null; then
    echo 'The sample runner accepted an existing output file' >&2
    exit 1
fi
