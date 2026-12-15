# Ventoy の USB（README「1 本の USB にまとめる」）を最新にする
#   1. リポジトリ（~/theta-os-by-nix）を取り込む
#   2. LiveUSB の ISO（試す＋メニューから入れる）を作り直して、USB の theta-os-live-*.iso を置き換える（30 分〜1 時間）
#   3. 文字だけのインストーラー（theta-netinstall-x86_64.iso）も Releases から新しくする
#   4. 聞いてから、追加パック（Office 2007）を作り直す
#   メニューの「Theta OS の USB を最新にする」で、ターミナルの窓で動く
#   theta-usb-update --no-live … ISO を作らない（2 を飛ばす）
set -euo pipefail
repo=${THETA_REPO:-$HOME/theta-os-by-nix}
rel=https://github.com/kiwiman0706-beep/theta-os-by-nix/releases/download/netinstall
live=1
[ "${1:-}" = "--no-live" ] && live=0

say() { printf '\n\033[1;33m== %s\033[0m\n' "$*"; }
bye() { printf '\n%s\n' "$*"; if [ -t 0 ]; then read -r -p "Enter で閉じる " _ || true; fi; }
trap 'bye "途中で止まりました。上の表示を確かめてください。"' ERR

# ── Ventoy の USB を探す
say "Ventoy の USB を探す"
dev=$(lsblk -prno NAME,LABEL | awk '$2 == "Ventoy" { print $1; exit }')
if [ -z "$dev" ]; then trap - ERR; bye "Ventoy の USB が見つかりません。挿してから、もう一度開いてください。"; exit 1; fi
mp=$(lsblk -no MOUNTPOINT "$dev" | head -n 1)
if [ -z "$mp" ]; then udisksctl mount -b "$dev" >/dev/null; mp=$(lsblk -no MOUNTPOINT "$dev" | head -n 1); fi
echo "$dev → $mp（空き $(df -h --output=avail "$mp" | tail -n 1 | tr -d ' ')）"

# ISO などを USB へ置く。いったん別の名前で書いて、中身を照合してから入れ替える（途中で抜いても古いものが残る）
put() { # 置くファイル  USB での名前
    local src=$1 name=$2 part="$mp/.$2.part"
    echo "コピー：$name（$(du -h "$src" | cut -f1)）"
    cp "$src" "$part"; sync
    if [ "$(sha256sum < "$src")" != "$(sha256sum < "$part")" ]; then rm -f "$part"; echo "!! コピーした中身が違います：$name"; return 1; fi
    mv -f "$part" "$mp/$name"; sync
    echo "  ✓ 照合した"
}

# ── 1. リポジトリ
say "設定（$repo）を取り込む"
if [ -d "$repo/.git" ]; then git -C "$repo" pull --ff-only || echo "（取り込めませんでした。手元の版で作ります）"; else echo "$repo がありません"; live=0; fi

# ── 2. LiveUSB の ISO
if [ "$live" = 1 ]; then
    say "LiveUSB の ISO を作る（30 分〜1 時間。この間も PC は使えます）"
    out=$(nix build "$repo#live-iso" --no-link --print-out-paths -L)
    iso=$(find "$out/iso" -name '*.iso' | head -n 1)
    name=$(basename "$iso")
    if [ -f "$mp/$name" ] && [ "$(stat -c %s "$mp/$name")" = "$(stat -c %s "$iso")" ] && cmp -s "$iso" "$mp/$name"; then
        echo "USB の $name は、もう最新です"
    else
        put "$iso" "$name"
        # 古い版の LiveUSB の ISO を消す（名前が theta-os-live- で始まるものだけ）
        find "$mp" -maxdepth 1 -name 'theta-os-live-*.iso' ! -name "$name" -print -delete
    fi
fi

# ── 3. 文字だけのインストーラー
say "文字だけのインストーラー（netinstall）を新しくする"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
if curl -fsSL -o "$tmp/n.sha256" "$rel/theta-netinstall-x86_64.iso.sha256"; then
    want=$(cut -d' ' -f1 < "$tmp/n.sha256")
    if [ -f "$mp/theta-netinstall-x86_64.iso" ] && [ "$(sha256sum < "$mp/theta-netinstall-x86_64.iso" | cut -d' ' -f1)" = "$want" ]; then
        echo "もう最新です"
    else
        curl -fL --progress-bar -o "$tmp/n.iso" "$rel/theta-netinstall-x86_64.iso"
        [ "$(sha256sum < "$tmp/n.iso" | cut -d' ' -f1)" = "$want" ] || { echo "!! 落とした ISO の sha256 が合いません"; exit 1; }
        put "$tmp/n.iso" theta-netinstall-x86_64.iso
        cp "$tmp/n.sha256" "$mp/theta-netinstall-x86_64.iso.sha256"
    fi
else
    echo "（Releases に届きませんでした。飛ばします）"
fi

# ── 4. 追加パック
if command -v theta-office2007 >/dev/null && [ -d "$HOME/.local/share/wine/office2007" ] && [ -t 0 ]; then
    say "追加パック"
    read -r -p "Office 2007 の追加パックを作り直しますか？（数分。y / N）" a || a=n
    case "$a" in y|Y) theta-office2007 export "$mp/theta-extras" ;; *) echo "そのまま" ;; esac
fi

sync
trap - ERR
say "できました"
find "$mp" -maxdepth 2 \( -iname '*.iso' -o -path '*/theta-extras/*' -o -name 'theta-wifi.txt' \) -exec du -h {} + | sed "s|$mp/||"
echo "空き $(df -h --output=avail "$mp" | tail -n 1 | tr -d ' ')"
bye "外すときは、ファイルの画面で取り出してから抜いてください。"
