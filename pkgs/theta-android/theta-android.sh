# theta-android — Waydroid（Android）をかんたんに使うための道具
#
#   theta-android setup        初めの準備（Android の本体を落として初期化。VM ならソフトウェア描画に）
#   theta-android apk <file>   APK を入れる（ファイルをダブルクリックしても同じ）
#   theta-android show         Android の画面を全部出す
#   theta-android stop         止める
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
    *)
        sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'
        ;;
esac
