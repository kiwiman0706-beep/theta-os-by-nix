# theta-android — Waydroid（Android）をかんたんに使うための道具
#
#   theta-android setup        初めの準備（Android の本体を Google Play 付きで落として初期化。VM ならソフトウェア描画に）
#   theta-android register     Google Play を使えるように、この Android を Google に登録する（初めに 1 回）
#   theta-android store        Google Play ストアを開く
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

# 本体の種類：GAPPS（Google Play 付き。ふつう）か VANILLA（Google なし）。THETA_ANDROID_VANILLA=1 で Google なし
system_type() { [ "${THETA_ANDROID_VANILLA:-}" = 1 ] && echo VANILLA || echo GAPPS; }

case "${1:-help}" in
    init)
        # root で動く（起動のときの theta-android-init.service と、setup から）。本体が無ければ落として初期化
        if [ ! -e /var/lib/waydroid/images/system.img ]; then
            echo "Android の本体（$(system_type)）を落として初期化します（1GB ほど）"
            waydroid init -s "$(system_type)"
        fi
        if is_vm; then
            # VM では Android 側の GPU が使えないことが多いので、ソフトウェア描画にしておく
            p=/var/lib/waydroid/waydroid_base.prop
            if [ -f "$p" ] && ! grep -q '^ro.hardware.egl=swiftshader' "$p"; then
                echo "VM なので、Android の描画をソフトウェアにします"
                sed -i "/^ro.hardware.gralloc=/d; /^ro.hardware.egl=/d" "$p"
                printf "ro.hardware.gralloc=default\nro.hardware.egl=swiftshader\n" >> "$p"
            fi
        fi
        ;;
    setup)
        sudo "$0" init
        sudo systemctl restart waydroid-container
        ensure_session
        notify "準備ができました。Google Play を使うには、続けて theta-android register（初めに 1 回）"
        echo "ARM 用のアプリを動かすには、「Waydroid Helper」の拡張機能から libhoudini（Intel の CPU）か libndk（AMD）を入れてください"
        ;;
    register)
        # Waydroid は Google に認められた端末ではないので、Android の ID を Google に登録しないと Play ストアに入れない
        ensure_session
        notify "Google Play の準備を確かめています…（Play ストアを一度開いておくと早い）"
        waydroid app launch com.android.vending >/dev/null 2>&1 || true
        id=""
        for _ in $(seq 30); do
            id=$(sudo waydroid shell -- sh -c 'ANDROID_RUNTIME_ROOT=/apex/com.android.runtime ANDROID_DATA=/data ANDROID_TZDATA_ROOT=/apex/com.android.tzdata ANDROID_I18N_ROOT=/apex/com.android.i18n sqlite3 /data/data/com.google.android.gsf/databases/gservices.db "select value from main where name = \"android_id\";"' 2>/dev/null | tr -dc '0-9')
            [ -n "$id" ] && break
            sleep 2
        done
        if [ -z "$id" ]; then
            notify "Android の ID が取れませんでした。Google Play 付きの本体ですか？（theta-android setup。Google なしで入れたときは sudo waydroid init -f -s GAPPS）"
            exit 1
        fi
        printf '%s' "$id" | wl-copy 2>/dev/null || true
        echo "Android の ID：$id（コピーしました）"
        echo "開いたページで Google にログインし、ID を貼って「登録」→ 数分〜数十分待ってから theta-android stop → theta-android store"
        xdg-open "https://www.google.com/android/uncertified" >/dev/null 2>&1 || true
        notify "ID をコピーしました。開いたページに貼って登録してください"
        ;;
    store)
        ensure_session
        waydroid app launch com.android.vending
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
        sed -n '/^# theta-android —/,/^set -eu/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'
        ;;
esac
