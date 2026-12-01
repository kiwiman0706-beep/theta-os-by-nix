# artcraft — ArtCraft Launcher（PhotoCraft・WordCraft など Craft アプリ群の入口）を最新で起動する
#
# 起動のたびに GitHub の最新版を確かめ、新しければ落として SHA-256 を確かめてから入れ替える。
# ランチャーが入れる各アプリ（AppImage）は、NixOS の AppImage 対応（binfmt）でそのまま動く。
set -eu

repo=storytold/craft-launcher
dir="${XDG_DATA_HOME:-$HOME/.local/share}/artcraft"
arch=$(uname -m)
mkdir -p "$dir"
cur=$(cat "$dir/version" 2>/dev/null || true)

latest=$(git ls-remote --tags --refs "https://github.com/$repo" 2>/dev/null \
    | sed -n 's#.*refs/tags/v\([0-9][0-9.]*\)$#\1#p' | sort -V | tail -n 1 || true)

if [ -n "$latest" ] && [ "$latest" != "$cur" ]; then
    name="artcraft-launcher-$latest-linux-$arch.AppImage"
    base="https://github.com/$repo/releases/download/v$latest"
    notify-send -a ArtCraft "ArtCraft" "ランチャー $latest を取ってきています…" 2>/dev/null || true
    tmp=$(mktemp -d)
    trap 'rm -rf "$tmp"' EXIT
    if curl -fsSL -o "$tmp/$name" "$base/$name" && curl -fsSL -o "$tmp/SHA256SUMS.txt" "$base/SHA256SUMS.txt"; then
        want=$(grep " \*\{0,1\}$name\$" "$tmp/SHA256SUMS.txt" | cut -d' ' -f1)
        got=$(sha256sum "$tmp/$name" | cut -d' ' -f1)
        if [ -n "$want" ] && [ "$want" = "$got" ]; then
            install -m 755 "$tmp/$name" "$dir/artcraft-launcher.AppImage"
            echo "$latest" > "$dir/version"
        else
            echo "SHA-256 が合いません。入れ替えません（$name）" >&2
        fi
    else
        echo "最新版を取れませんでした。今あるものを使います" >&2
    fi
fi

[ -x "$dir/artcraft-launcher.AppImage" ] || { echo "ArtCraft Launcher がありません（ネットにつながっているか確認してください）" >&2; exit 1; }
exec appimage-run "$dir/artcraft-launcher.AppImage" "$@"
