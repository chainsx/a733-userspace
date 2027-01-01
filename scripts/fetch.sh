#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .cache
cd .cache
radxa=43fe44a304e8c06c6275769c4731ff82265325a7
sdk=fc90006d0f6569da2f6726c2d8395877686f5aca
driver=8aed9111738de10c736fb93d952bd782c865eaa6
while read -r hash file; do
    case "$file" in
        mesa.tar.xz) url=https://archive.mesa3d.org/mesa-24.0.1.tar.xz ;;
        galcore.tar.gz) url=https://codeload.github.com/reef1994/a733-llama-npu-stack/tar.gz/$driver ;;
        *.deb) url=https://raw.githubusercontent.com/radxa/allwinner-debian/$radxa/packages/arm64/xserver/$file ;;
        lib*.so*) url=https://raw.githubusercontent.com/ZIFENG278/ai-sdk/$sdk/unified-tina/lib/aarch64-none-linux-gnu/$file ;;
        *) exit 1 ;;
    esac
    if ! printf '%s  %s\n' "$hash" "$file" | sha256sum --status -c 2>/dev/null; then
        echo "Fetching $url" >&2
        curl --proto '=https' -fLsS --retry 5 --retry-all-errors --connect-timeout 30 -o "$file.part" "$url"
        printf '%s  %s.part\n' "$hash" "$file" | sha256sum --quiet -c -
        mv "$file.part" "$file"
    fi
    printf '%s  %s  %s\n' "$hash" "$file" "$url"
done < ../sources.sha256
