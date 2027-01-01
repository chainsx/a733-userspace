#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export LC_ALL=C
umask 022
url=${REPO_URL:-file://$PWD/out/site}
[[ $url =~ ^(https://|file:///)[^[:space:]]+$ ]] || { echo "Invalid REPO_URL" >&2; exit 1; }
export GNUPGHOME=${GNUPGHOME:-$PWD/.keys}
key=${APT_SIGNING_KEY:-}
if [[ -z $key ]]; then
    key=$(gpg --batch --with-colons --list-secret-keys | awk -F: '$1=="sec"{primary=1} $1=="fpr" && primary {print $10; primary=0}')
fi
[[ $key =~ ^[[:xdigit:]]{40}$ ]] || { echo "Set APT_SIGNING_KEY to one signing key fingerprint." >&2; exit 1; }

site=$(mktemp -d "$PWD/out/site.XXXXXX")
trap 'rm -rf "$site"' EXIT
chmod 755 "$site"
mkdir "$site/debian"
cp out/debs/*.deb "$site/debian/"
cp out/debs/BUILD-MANIFEST.txt "$site/"
gpg --batch --export-options export-minimal --export "$key" > "$site/KEY.gpg"
test -s "$site/KEY.gpg"
cat > "$site/a733.sources" <<SOURCES
Types: deb
URIs: ${url%/}/debian/
Suites: ./
Architectures: arm64
Signed-By: /etc/apt/keyrings/a733.gpg
SOURCES
(
    cd "$site/debian"
    apt-ftparchive packages . > Packages
    gzip -9nc Packages > Packages.gz
    apt-ftparchive -o APT::FTPArchive::Release::Origin=chainsx \
        -o APT::FTPArchive::Release::Label=A733 \
        -o APT::FTPArchive::Release::Architectures=arm64 release . > ../Release
    mv ../Release .
    sign=(gpg --batch --local-user "$key" --digest-algo SHA512)
    "${sign[@]}" --clearsign -o InRelease Release
    "${sign[@]}" --armor --detach-sign -o Release.gpg Release
    gpgv --keyring "$site/KEY.gpg" InRelease
    gpgv --keyring "$site/KEY.gpg" Release.gpg Release
)
rm -rf out/site
mv "$site" out/site
echo "APT repository at out/site, signing key $key"
