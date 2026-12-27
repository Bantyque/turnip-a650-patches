#!/usr/bin/env bash
# install.sh - install a Banty Turnip driver on Pocknix (Retroid Pocket 5).
#
#   Download a prebuilt driver from the latest release (fast, no compiling):
#     curl -fsSL https://raw.githubusercontent.com/OWNER/turnip-a650-patches/main/install.sh | bash -s -- prebuilt banty-ultra
#
#   Build it on the console from source (30-90 minutes; patches are applied to a pinned Mesa snapshot):
#     curl -fsSL https://raw.githubusercontent.com/OWNER/turnip-a650-patches/main/install.sh | bash -s -- build ultra+ubwc
#
# Read the script before piping it into a shell. Remove a driver again with:
#     rm -rf ~/.local/share/pocknix/turnip/<name>
set -euo pipefail

REPO="${REPO:-OWNER/banty-turnip}"    # <- set to your GitHub "user/repository" after publishing
DEST="$HOME/.local/share/pocknix/turnip"
mode="${1:-}"; arg="${2:-}"

die() { echo "ERROR: $*" >&2; exit 1; }
[ "$(uname -m)" = aarch64 ] || die "this is for the Retroid Pocket 5 (aarch64)"

case "$mode" in
  prebuilt)
    name="${arg:-banty-ultra}"
    url="https://github.com/$REPO/releases/latest/download/$name.zip"
    tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
    echo "downloading $url"
    curl --fail --location --retry 3 "$url" --output "$tmp/driver.zip" || die "download failed (does the release contain $name.zip?)"
    mkdir -p "$DEST"
    python3 -m zipfile -e "$tmp/driver.zip" "$DEST"
    ls -l "$DEST/$name"
    echo "Done. Pocknix Control -> game -> Mesa Version -> pick the Banty Turnip entry."
    ;;
  build)
    set_name="${arg:-ultra}"
    dir="$HOME/banty-turnip"
    rm -rf "$dir" && mkdir -p "$dir"
    echo "downloading the sources"
    curl --fail --location --retry 3 "https://github.com/$REPO/archive/refs/heads/main.tar.gz" | tar xz -C "$dir" --strip-components=1
    cd "$dir"
    echo "checking that the patches apply (a few minutes)"
    DRY_RUN=1 PATCH_SET="$set_name" ./build-turnip.sh
    echo "building (30-90 minutes); close games and keep the charger connected"
    NAME="banty-$set_name" PATCH_SET="$set_name" ./build-turnip.sh
    ;;
  *)
    cat <<'USAGE'
usage: install.sh prebuilt [name]     download a driver from the latest release (default name: banty-ultra)
       install.sh build [patch set]   compile on the console (default patch set: ultra)
patch sets: a650, a650+coherent, a650+autotune, max, ultra, ultra+ubwc, armada
USAGE
    exit 1 ;;
esac
