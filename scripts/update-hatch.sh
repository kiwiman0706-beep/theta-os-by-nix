#!/usr/bin/env bash
# Theta Hatch シリーズのアプリ（pkgs/theta-*-hatch）を、GitHub の Releases の最新版に上げる。
#   scripts/update-hatch.sh            # すべて
#   scripts/update-hatch.sh music      # pkgs/theta-music-hatch だけ
# 各パッケージの default.nix の version と hash を書き換えるだけ（入れるのは rebuild か、毎日の自動更新）。
# prerelease（版に「-」が付くもの）は入れない。
set -euo pipefail
cd "$(dirname "$0")/.."

dirs=()
if [ $# -gt 0 ]; then
  for n in "$@"; do dirs+=("pkgs/theta-$n-hatch"); done
else
  for d in pkgs/theta-*-hatch; do [ -d "$d" ] && dirs+=("$d"); done
fi

changed=0
for d in "${dirs[@]}"; do
  f="$d/default.nix"
  [ -f "$f" ] || { echo "$f がありません" >&2; exit 1; }
  repo=$(grep -o 'github.com/kiwiman0706-beep/[A-Za-z0-9._-]*' "$f" | head -1 | cut -d/ -f2-)
  cur=$(sed -n 's/^ *version = "\(.*\)";/\1/p' "$f" | head -1)
  # releases/latest は最新の正式版（prerelease を除く）の tag のページへ飛ぶ。その行き先から版を読む（API の回数制限を受けない）
  tag=$(curl -fsSL -o /dev/null -w '%{url_effective}' "https://github.com/$repo/releases/latest" | sed -n 's|.*/releases/tag/||p')
  new=${tag#v}
  if [ -z "$new" ]; then echo "$repo：最新版が分かりません" >&2; continue; fi
  case "$new" in *-*) echo "$repo：$new は prerelease なので入れない"; continue;; esac
  if [ "$new" = "$cur" ]; then echo "$repo：$cur のまま"; continue; fi
  url=$(sed -n 's/^ *url = "\(.*\)";/\1/p' "$f" | head -1)
  url=${url//\$\{version\}/$new}
  hash=$(nix --extra-experimental-features nix-command store prefetch-file --json "$url" | sed -n 's/.*"hash": *"\([^"]*\)".*/\1/p')
  [ -n "$hash" ] || { echo "$url を取れません" >&2; exit 1; }
  sed -i -e "s|^\( *version = \)\"$cur\";|\1\"$new\";|" -e "s|^\( *hash = \)\"sha256-[^\"]*\";|\1\"$hash\";|" "$f"
  echo "$repo：$cur → $new"
  changed=1
done
[ "$changed" = 1 ] && echo "変わりました（rebuild で入ります）" || true
