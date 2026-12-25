#!/usr/bin/env bash
# KLayout Penguin の新しい版を Release に上げ、flake.nix と flake.lock をその版にする。
#   ./scripts/release-klayout-penguin.sh klayout-penguin.tar.xz
# 書庫は、KLayout Penguin のリポジトリの penguin/nix/archive で作る。
# 上げた版は消さない。版ごとにタグが違うので、作業の途中でも、前の版を使っている人の環境は壊れない。
set -euo pipefail
cd "$(dirname "$0")/.."

archive=$1
repo=PenguinEino/eda
version=$(tar xJOf "$archive" klayout-penguin/VERSION)
[[ $version =~ ^[0-9]{8}-[0-9a-f]{7}$ ]] || { echo "版が読めません: $version" >&2; exit 1; }
tag=klayout-penguin-$version
url=https://github.com/$repo/releases/download/$tag/klayout-penguin.tar.xz

if ! gh release view "$tag" -R "$repo" >/dev/null 2>&1; then
  cp "$archive" "${TMPDIR:-/tmp}/klayout-penguin.tar.xz"
  gh release create "$tag" "${TMPDIR:-/tmp}/klayout-penguin.tar.xz" -R "$repo" --latest=false \
    --title "KLayout Penguin $version" \
    --notes "flake.nix が使う、ビルド済みの KLayout Penguin です。手で取ってくる必要はありません。
ソース: https://github.com/PenguinEino/klayout-penguin/commit/${version#*-}"
fi

sed -i.old -E "s|(klayout-penguin\.url = \")[^?]*\?|\1$url?|" flake.nix
rm flake.nix.old
grep -qF "$url?dir=penguin/nix" flake.nix
nix flake update klayout-penguin
# 上がった物が、手元の物と同じか（途中で切れていないか）
nix eval --raw .#klayout-penguin.version
echo
