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

CFG=${THETA_WAYDROID_CFG:-/var/lib/waydroid/waydroid.cfg}
OVL=${THETA_WAYDROID_OVERLAY:-/var/lib/waydroid/overlay/system}   # Android の system に重ねる所（Waydroid が起動のときに重ねる）

# waydroid.cfg の [properties] に 1 つ書く（同じ名前があれば置き換え）
set_prop() {
    [ -f "$CFG" ] || return 0
    grep -q '^\[properties\]' "$CFG" || printf '\n[properties]\n' >> "$CFG"
    sed -i "/^$1 *=/d" "$CFG"
    sed -i "/^\[properties\]/a $1 = $2" "$CFG"
}

# libhoudini：x86 の PC で ARM 用のアプリを動かす（Intel の翻訳の部品。AMD でもたいてい動く）
#   waydroid_script と同じ版を GitHub から取り、コミットの ID で中身を確かめてから入れる
HOUDINI_REPO=https://github.com/supremegamers/vendor_intel_proprietary_houdini
houdini_rev() {
    case "${THETA_ANDROID_VERSION:-11}" in  # Waydroid の公式の本体は Android 11（LineageOS 18.1）
        13) echo 2f8f088671182e17e67321e098e8411a3972a628 ;;
        *)  echo 81f2a51ef539a35aead396ab7fce2adf89f46e88 ;;
    esac
}
install_houdini() {
    rev=$(houdini_rev)
    tmp=$(mktemp -d)
    echo "ARM 用のアプリを動かす部品（libhoudini）を入れます（250MB ほど）"
    git -C "$tmp" init -q
    if ! git -C "$tmp" fetch -q --depth 1 "$HOUDINI_REPO" "$rev"; then
        echo "libhoudini を取れませんでした（ネットを確認）"; rm -rf "$tmp"; return 1
    fi
    git -C "$tmp" checkout -q FETCH_HEAD
    if [ "$(git -C "$tmp" rev-parse HEAD)" != "$rev" ]; then
        echo "libhoudini の中身が合わないので入れません"; rm -rf "$tmp"; return 1
    fi
    mkdir -p "$OVL"
    cp -r "$tmp/prebuilts/." "$OVL/"
    rm -rf "$tmp"
    mkdir -p "$OVL/etc/init"
    cat > "$OVL/etc/init/houdini.rc" <<'RC'
on early-init
    mount binfmt_misc binfmt_misc /proc/sys/fs/binfmt_misc

on property:ro.enable.native.bridge.exec=1
    exec -- /system/bin/sh -c "echo ':arm_exe:M::\\x7f\\x45\\x4c\\x46\\x01\\x01\\x01\\x00\\x00\\x00\\x00\\x00\\x00\\x00\\x00\\x00\\x02\\x00\\x28::/system/bin/houdini:P' > /proc/sys/fs/binfmt_misc/register"
    exec -- /system/bin/sh -c "echo ':arm_dyn:M::\\x7f\\x45\\x4c\\x46\\x01\\x01\\x01\\x00\\x00\\x00\\x00\\x00\\x00\\x00\\x00\\x00\\x03\\x00\\x28::/system/bin/houdini:P' >> /proc/sys/fs/binfmt_misc/register"
    exec -- /system/bin/sh -c "echo ':arm64_exe:M::\\x7f\\x45\\x4c\\x46\\x02\\x01\\x01\\x00\\x00\\x00\\x00\\x00\\x00\\x00\\x00\\x00\\x02\\x00\\xb7::/system/bin/houdini64:P' >> /proc/sys/fs/binfmt_misc/register"
    exec -- /system/bin/sh -c "echo ':arm64_dyn:M::\\x7f\\x45\\x4c\\x46\\x02\\x01\\x01\\x00\\x00\\x00\\x00\\x00\\x00\\x00\\x00\\x00\\x03\\x00\\xb7::/system/bin/houdini64:P' >> /proc/sys/fs/binfmt_misc/register"
RC
    # 持ち主と権限（waydroid_script と同じ：bin は root:shell(2000) で実行できるように、ほかは root:root で読めるように）
    chown -R 0:0 "$OVL/bin" "$OVL/lib" "$OVL/lib64" "$OVL/etc/binfmt_misc" "$OVL/etc/init/houdini.rc"
    chmod -R a+rX,u+w "$OVL/lib" "$OVL/lib64" "$OVL/etc/binfmt_misc" "$OVL/etc/init/houdini.rc"
    chgrp -R 2000 "$OVL/bin"
    chmod -R a+rx,u+w "$OVL/bin"
    set_prop ro.product.cpu.abilist x86_64,x86,arm64-v8a,armeabi-v7a,armeabi
    set_prop ro.product.cpu.abilist32 x86,armeabi-v7a,armeabi
    set_prop ro.product.cpu.abilist64 x86_64,arm64-v8a
    set_prop ro.dalvik.vm.native.bridge libhoudini.so
    set_prop ro.enable.native.bridge.exec 1
    set_prop ro.dalvik.vm.isa.arm x86
    set_prop ro.dalvik.vm.isa.arm64 x86_64
    echo "libhoudini を入れました"
}

case "${1:-help}" in
    init)
        # root で動く（起動のたびの theta-android-init.service と、setup から）。済んでいる所は飛ばす
        changed=0; failed=0
        if [ ! -e /var/lib/waydroid/images/system.img ]; then
            echo "Android の本体（$(system_type)）を落として初期化します（1GB ほど）"
            waydroid init -s "$(system_type)"
        fi
        if is_vm && ! grep -q '^ro.hardware.egl *= *swiftshader' "$CFG" 2>/dev/null; then
            # VM では Android 側の GPU が使えないことが多いので、ソフトウェア描画にしておく
            echo "VM なので、Android の描画をソフトウェアにします"
            set_prop ro.hardware.gralloc default
            set_prop ro.hardware.egl swiftshader
            changed=1
        fi
        if [ "$(uname -m)" = x86_64 ] && [ "${THETA_ANDROID_NO_HOUDINI:-}" != 1 ] && [ ! -e "$OVL/lib64/libhoudini.so" ]; then
            if install_houdini; then changed=1; else failed=1; fi
        fi
        if [ "$changed" = 1 ]; then
            waydroid upgrade -o   # 設定（waydroid.cfg）を Android の設定に書き直す（落とし直しはしない）
        fi
        [ "$failed" = 0 ]   # 失敗したら、起動のときのサービスがあとでやり直す
        ;;
    setup)
        sudo "$0" init
        sudo systemctl restart waydroid-container
        ensure_session
        notify "準備ができました。Google Play を使うには、続けて theta-android register（初めに 1 回）"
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
