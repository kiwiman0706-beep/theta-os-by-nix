# theta-android — Waydroid（Android）をかんたんに使うための道具
#
#   theta-android setup        初めの準備（Android の本体を落として初期化。VM ならソフトウェア描画に）
#   theta-android apk <file>   APK を入れる（ファイルをダブルクリックしても同じ）
#   theta-android show         Android の画面を全部出す
#   theta-android stop         止める
#   theta-android hatch        Theta Hatch の更新ハブ（Home Hatch）を入れる。ほかの Hatch は Home から
#   theta-android hatch all    Android 版の Hatch をまとめて入れる（Fold5 専用の Camera・車載用の Navi は除く）
#   theta-android hatch <id>…  指定した Hatch を入れる（id は theta-android hatch list で）
set -eu

is_vm() { [ "${THETA_VM:-}" = 1 ] || systemd-detect-virt -q; }
notify() { notify-send -a Theta "Android" "$*" 2>/dev/null || true; echo "$*"; }

ensure_session() {
    if ! waydroid status 2>/dev/null | grep -q "Session:.*RUNNING"; then
        notify "Android を起動しています…"
        (waydroid session start >/dev/null 2>&1 &)
        for _ in $(seq 60); do
            waydroid status 2>/dev/null | grep -q "Session:.*RUNNING" && return 0
            sleep 1
        done
        notify "Android が起動しませんでした（theta-android setup は済んでいますか？）"
        exit 1
    fi
}

case "${1:-help}" in
    setup)
        if [ ! -e /var/lib/waydroid/images/system.img ]; then
            echo "Android の本体を落として初期化します（数百 MB〜1GB 程度）"
            sudo waydroid init
        fi
        if is_vm; then
            # VM では Android 側の GPU が使えないことが多いので、ソフトウェア描画にしておく
            echo "VM なので、Android の描画をソフトウェアにします"
            sudo sh -c 'p=/var/lib/waydroid/waydroid_base.prop
                sed -i "/^ro.hardware.gralloc=/d; /^ro.hardware.egl=/d" "$p"
                printf "ro.hardware.gralloc=default\nro.hardware.egl=swiftshader\n" >> "$p"'
        fi
        sudo systemctl restart waydroid-container
        ensure_session
        notify "準備ができました。ARM 用のアプリを動かすには、「Waydroid Helper」の拡張機能から libndk（AMD）か libhoudini（Intel）を入れてください"
        ;;
    apk)
        [ -n "${2:-}" ] && [ -f "$2" ] || { echo "使い方: theta-android apk <ファイル.apk>"; exit 1; }
        ensure_session
        waydroid app install "$2"
        notify "$(basename "$2") を入れました"
        ;;
    show)
        ensure_session
        waydroid show-full-ui
        ;;
    stop)
        waydroid session stop || true
        ;;
    hatch)
        owner=kiwiman0706-beep
        catalog=$(curl -fsSL "https://raw.githubusercontent.com/$owner/Theta.Hatch.Series/main/catalog/apps.json") \
            || { echo "Hatch の一覧を取れませんでした（ネットを確認）"; exit 1; }
        # Android 版のあるアプリ：id と リポジトリ
        android=$(printf '%s' "$catalog" | jq -r '.apps[] | select(.platforms | index("android")) | "\(.id) \(.target.repo)"')
        shift
        case "${1:-home}" in
            list)
                printf '%s\n' "$android" | while read -r id repo; do printf '%-10s %s\n' "$id" "$repo"; done
                exit 0 ;;
            all) ids=$(printf '%s\n' "$android" | awk '$1 != "camera" && $1 != "navi" { print $1 }') ;;
            home) ids=home ;;
            *) ids="$*" ;;
        esac
        ensure_session
        tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
        for id in $ids; do
            repo=$(printf '%s\n' "$android" | awk -v i="$id" '$1 == i { print $2 }')
            [ -n "$repo" ] || { echo "$id: Android 版がありません（theta-android hatch list）"; continue; }
            rel=$(curl -fsSL "https://api.github.com/repos/$owner/$repo/releases/latest") \
                || { echo "$id: リリースがまだありません"; continue; }
            url=$(printf '%s' "$rel" | jq -r '[.assets[] | select(.name | endswith(".apk"))][0].browser_download_url // empty')
            digest=$(printf '%s' "$rel" | jq -r '[.assets[] | select(.name | endswith(".apk"))][0].digest // empty')
            tag=$(printf '%s' "$rel" | jq -r '.tag_name')
            [ -n "$url" ] || { echo "$id: リリース $tag に APK がありません"; continue; }
            echo "$id: $tag を取ってきています…"
            curl -fsSL -o "$tmp/$id.apk" "$url" || { echo "$id: 取れませんでした"; continue; }
            if [ -n "$digest" ]; then
                got="sha256:$(sha256sum "$tmp/$id.apk" | cut -d' ' -f1)"
                [ "$got" = "$digest" ] || { echo "$id: SHA-256 が合わないので入れません"; continue; }
            fi
            waydroid app install "$tmp/$id.apk" && echo "$id: 入れました（$tag）"
        done
        notify "Hatch を入れました。ほかの Hatch や更新は Theta Home Hatch の設定 → HATCH から"
        ;;
    *)
        sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'
        ;;
esac
