#!/usr/bin/env bash
# sky130・gf180mcu を ciel-releases の最新版に上げ、pdks.json の版とハッシュを書き換える。
#   ./scripts/update-pdks.sh          # 版を上げ、この OS のハッシュを入れる
#   ./scripts/update-pdks.sh --fill   # 版はそのままで、この OS のハッシュだけを入れる
# ハッシュは macOS と Linux で違うことがあり、それぞれの OS でしか計算できない。
# 片方の OS で版を上げたら、もう片方の OS で --fill を実行する（update.yml がそうしている）。
# 変わったものを UPDATE_SUMMARY（指定があれば）に 1 行ずつ書く。
set -euo pipefail
cd "$(dirname "$0")/.."

fake="sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="
case $(uname) in Darwin) os=darwin ;; *) os=linux ;; esac
summary="${UPDATE_SUMMARY:-/dev/null}"

get_field() { jq -r --arg f "$1" --arg k "$2" '.[$f][$k]' pdks.json; }
set_field() { # family field value
  local tmp
  tmp=$(mktemp)
  jq --arg f "$1" --arg k "$2" --arg v "$3" '.[$f][$k] = $v' pdks.json > "$tmp"
  mv "$tmp" pdks.json
}

for family in sky130 gf180mcu; do
  current=$(get_field "$family" version)
  if [ "${1:-}" != --fill ]; then
    ciel="$(nix build --no-link --print-out-paths .#ciel)/bin/ciel"
    latest=$("$ciel" ls-remote --pdk-family "$family" | head -1)
    if [ "$latest" != "$current" ]; then
      set_field "$family" version "$latest"
      set_field "$family" darwin "$fake"
      set_field "$family" linux "$fake"
      echo "$family ${current:0:7} → ${latest:0:7}" >> "$summary"
      current=$latest
    fi
  fi
  if [ "$(get_field "$family" "$os")" != "$fake" ]; then
    echo "$family: ${current:0:7} のまま"
    continue
  fi
  echo "$family: ${current:0:7} の $os のハッシュを計算"

  # 仮のハッシュでビルドして、本当のハッシュを Nix に教えてもらう
  hash=$(nix build --no-link ".#pdk-$family" 2>&1 | sed -n 's/.*got: *\(sha256-[A-Za-z0-9+/=]*\).*/\1/p' | head -1 || true)
  if [ -z "$hash" ]; then
    echo "$family: ハッシュを取得できませんでした" >&2
    exit 1
  fi
  set_field "$family" "$os" "$hash"
  nix build --no-link ".#pdk-$family" # 正しいハッシュで通ることを確かめる
done
