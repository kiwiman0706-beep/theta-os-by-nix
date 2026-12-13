# theta-extra — 自分で入れたソフト（Wine の Office など）を「追加パック」にして USB に持ち歩き、ほかの PC に入れる
#
#   theta-extra export ID "名前" "説明" パス...   ホームの中のパスをまとめて ID.tar.zst ＋ ID.txt にする
#       書き出し先：-o フォルダ（無ければ、つながっている Ventoy の USB の theta-extras/、それも無ければ ~/theta-extras/）
#   theta-extra install ファイル.tar.zst          入れたあとの PC に、追加パックを入れる（ホームに展開）
#   theta-extra list [フォルダ]                   追加パックの一覧
#
# 追加パックの形（netinstall が読む）：theta-extras/ID.tar.zst（ホームからの相対パスで固めたもの）と
#   theta-extras/ID.txt（1 行目＝名前、2 行目＝説明。インストーラーの文字の画面は日本語を出せないので英語がおすすめ）
# 中身（ソフトの本体・プロダクトキー）は GitHub には置かない。USB と手元だけ
set -euo pipefail

die() { echo "theta-extra: $*" >&2; exit 1; }

usb_dir() {
    # Ventoy の USB（区画の名前 Ventoy）か、theta-extras/ のあるドライブ
    local mp
    for mp in $(findmnt -rno TARGET -t vfat,exfat,ntfs,ntfs3,fuseblk 2>/dev/null); do
        mp=$(printf '%b' "$mp")
        if [ -d "$mp/theta-extras" ] || [ "$(findmnt -no LABEL "$mp" 2>/dev/null)" = Ventoy ]; then
            echo "$mp/theta-extras"; return 0
        fi
    done
    return 1
}

cmd=${1:-help}; shift || true
case "$cmd" in
    export)
        out=""
        if [ "${1:-}" = -o ]; then out=$2; shift 2; fi
        [ $# -ge 4 ] || die "使い方：theta-extra export [-o フォルダ] ID \"名前\" \"説明\" パス..."
        id=$1 name=$2 desc=$3; shift 3
        [[ $id =~ ^[a-z0-9][a-z0-9._-]*$ ]] || die "ID は英小文字・数字・. _ - だけ（例：office2007）"
        [ -n "$out" ] || out=$(usb_dir) || out="$HOME/theta-extras"
        mkdir -p "$out"
        rel=()
        for p in "$@"; do
            p=${p%/}
            case "$p" in "$HOME"/*) p=${p#"$HOME"/} ;; /*) die "ホームの外は入れられません：$p" ;; esac
            [ -e "$HOME/$p" ] || die "見つかりません：~/$p"
            rel+=("$p")
        done
        echo "== まとめる：${rel[*]}"
        tar -C "$HOME" --zstd -cf "$out/$id.tar.zst.part" "${rel[@]}"
        mv "$out/$id.tar.zst.part" "$out/$id.tar.zst"
        printf '%s\n%s\n' "$name" "$desc" > "$out/$id.txt"
        sync
        echo "== できました：$out/$id.tar.zst（$(du -h "$out/$id.tar.zst" | cut -f1)）"
        ;;
    install)
        f=${1:-}; [ -f "$f" ] || die "使い方：theta-extra install ファイル.tar.zst"
        echo "== ホームに展開：$f"
        tar -C "$HOME" --zstd -xf "$f" --no-same-owner
        update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
        echo "== 完了（START に出ないときは、ログアウトして入り直す）"
        ;;
    list)
        d=${1:-}; [ -n "$d" ] || d=$(usb_dir) || d="$HOME/theta-extras"
        [ -d "$d" ] || die "フォルダがありません：$d"
        for f in "$d"/*.tar.zst; do
            [ -e "$f" ] || continue
            t="${f%.tar.zst}.txt"
            printf '%-16s %6s  %s\n' "$(basename "$f" .tar.zst)" "$(du -h "$f" | cut -f1)" "$(head -n1 "$t" 2>/dev/null)"
        done
        ;;
    *) echo "使い方："
       echo "  theta-extra export [-o フォルダ] ID \"名前\" \"説明\" パス...   追加パックを作る（USB の theta-extras/ へ）"
       echo "  theta-extra install ファイル.tar.zst                     追加パックをこの PC に入れる"
       echo "  theta-extra list [フォルダ]                              一覧" ;;
esac
