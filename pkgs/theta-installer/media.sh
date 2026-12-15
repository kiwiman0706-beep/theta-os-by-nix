# LiveUSB のインストーラー（shell/installer.qml）の手伝い：USB などのドライブにある追加パック・Wi-Fi の一覧を読む（root で動かす）
#   theta-install-media extras          … 追加パック：1 行に「ファイル<TAB>名前<TAB>大きさ<TAB>説明」
#   theta-install-media wifi            … theta-wifi.txt の中身：1 行に「SSID<TAB>パスワード」
#   theta-install-media apply ホーム ファイル...  … 追加パックをホーム（/mnt/home/kiwi など）に展開する
# ドライブの付け方は netinstall/theta-netinstall.sh の mount_media と同じ（直すときは両方）。
#   Ventoy の USB から起動したときは、起動に使っている区画を Ventoy が使っていて直接は付けられないので、
#   親のディスクから区画の位置をずらして読む（loop・offset）
set -u
MEDIA_LIST=/run/theta-media/list
mount_media() {
    [ -f "$MEDIA_LIST" ] && return 0
    mkdir -p /run/theta-media; : > "$MEDIA_LIST"
    local line NAME FSTYPE UUID MOUNTPOINT dev fs mp n=0 name pk start size seen=" "
    ok() { echo "$mp" >> "$MEDIA_LIST"; [ -z "$UUID" ] || seen+="$UUID "; }
    while read -r line; do
        eval "$line"   # lsblk -P の NAME="…" FSTYPE="…" …
        dev=$NAME; fs=$FSTYPE; mp=$MOUNTPOINT
        case "$fs" in vfat|exfat|ntfs|ntfs3|ext4|ext3|ext2|btrfs) ;; *) continue ;; esac
        [ -n "$UUID" ] && [[ $seen == *" $UUID "* ]] && continue
        if [ -n "$mp" ]; then ok; continue; fi
        n=$((n + 1)); mp=/run/theta-media/$n
        mkdir -p "$mp"
        if mount -o ro "$dev" "$mp" 2>/dev/null; then ok; continue; fi
        name=${dev##*/}
        pk=$(lsblk -no PKNAME "$dev" 2>/dev/null | head -n 1)
        start=$(cat "/sys/class/block/$name/start" 2>/dev/null || true)
        size=$(cat "/sys/class/block/$name/size" 2>/dev/null || true)
        if [ -n "$pk" ] && [ -n "$start" ] && [ -n "$size" ] && \
            mount -t "$fs" -o "ro,loop,offset=$((start * 512)),sizelimit=$((size * 512))" "/dev/$pk" "$mp" 2>/dev/null; then
            ok; continue
        fi
        rmdir "$mp"
    done < <(lsblk -Ppno NAME,FSTYPE,UUID,MOUNTPOINT 2>/dev/null)
}

case "${1:-}" in
    extras)
        mount_media
        while read -r d; do
            for f in "$d"/theta-extras/*.tar.zst; do
                [ -f "$f" ] || continue
                t=${f%.tar.zst}.txt
                printf '%s\t%s\t%s\t%s\n' "$f" "$(head -n 1 "$t" 2>/dev/null || basename "$f" .tar.zst)" \
                    "$(du -h "$f" | cut -f1)" "$(sed -n 2p "$t" 2>/dev/null)"
            done
        done < "$MEDIA_LIST"
        ;;
    wifi)
        mount_media
        while read -r d; do
            for f in "$d"/theta-wifi.txt "$d"/wifi.txt; do
                [ -f "$f" ] || continue
                # 1 行に 1 つ、SSID とパスワードをタブかカンマで区切る（# で始まる行は読まない）
                sed -e 's/\r$//' -e '/^[[:space:]]*#/d' -e '/^[[:space:]]*$/d' "$f" | while IFS= read -r l; do
                    case "$l" in *$'\t'*) printf '%s\t%s\n' "${l%%$'\t'*}" "${l#*$'\t'}" ;;
                                 *,*) printf '%s\t%s\n' "${l%%,*}" "${l#*,}" ;; esac
                done
            done
        done < "$MEDIA_LIST"
        ;;
    apply)
        home=${2:?ホームのフォルダ}; shift 2
        mkdir -p "$home"
        rc=0
        for f in "$@"; do
            echo "追加：$(head -n 1 "${f%.tar.zst}.txt" 2>/dev/null || basename "$f")"
            tar -C "$home" --zstd -xf "$f" --no-same-owner || { echo "!! 追加パックを入れられませんでした：$f"; rc=1; }
        done
        chown -R 1000:100 "$home"
        exit $rc
        ;;
    *) echo "使い方：theta-install-media extras | wifi | apply ホーム ファイル..."; exit 1 ;;
esac
