# theta-netinstall — 小さい USB（NixOS 公式の最小 ISO ＋これ）から Theta OS を入れる
#   起動すると tty1 で自動で動く。Wi-Fi → GitHub から設定 → 機種 → ディスク → パスワード → インストール
#   文字の画面（Linux の VT）は日本語を出せないので、画面の文は英語
#   Wi-Fi の一覧：USB の後ろの区画（THETA-DATA）か、どこかの FAT・exFAT などのドライブに theta-wifi.txt
#     （1 行に「SSID<Tab>パスワード」か「SSID,パスワード」）
#   変えたいとき：THETA_REPO（リポジトリ）・THETA_BRANCH（初めは main）・THETA_NETINSTALL_DRYRUN=1（入れずに最後まで聞くだけ）

REPO="${THETA_REPO:-https://github.com/kiwiman0706-beep/theta-os-by-nix}"
BRANCH="${THETA_BRANCH:-main}"
SRC=/tmp/theta-src
DRY="${THETA_NETINSTALL_DRYRUN:-0}"

b() { printf '\033[1m%s\033[0m' "$*"; }
step() { printf '\n\033[1;33m== %s\033[0m\n' "$*"; }
warn() { printf '\033[1;31m!! %s\033[0m\n' "$*"; }
ask() { local a; read -r -p "$1" a || a=""; printf '%s' "$a"; }

online() { curl -sf --max-time 6 https://cache.nixos.org/nix-cache-info >/dev/null 2>&1; }

SEAL=${THETA_SEAL:-@seal@} # 紋章のアート（ANSI の色つき文字。netinstall/seal.ans）

banner() {
    clear
    local text=(
        ""
        "\033[1;33mTHETA OS\033[0m"
        "\033[33mNETWORK INSTALLER\033[0m"
        "---------------------------------"
        "The config and all apps are"
        "downloaded during the install."
        ""
        "Steps:"
        "  Wi-Fi -> machine -> disk"
        "  -> password -> install"
        ""
        "Ctrl+C at any time = stop"
        "(you get a shell; run"
        "\"sudo theta-netinstall\" again)"
    )
    local cols i=0 line
    cols=$(stty size 2>/dev/null | awk '{ print $2 }')
    if [ -r "$SEAL" ] && [ "${cols:-0}" -ge 80 ]; then
        # 左に紋章、右（45 桁め）に説明
        echo
        while IFS= read -r line; do
            printf ' %s\033[45G' "$line"
            [ "$i" -lt "${#text[@]}" ] && printf '%b' "${text[$i]}"
            echo
            i=$((i + 1))
        done <"$SEAL"
    else
        for line in "${text[@]}"; do printf '   %b\n' "$line"; done
    fi
    echo
}

# ── Wi-Fi ─────────────────────────────────────────────────────────────────
wifi_dev() { nmcli -t -f DEVICE,TYPE device 2>/dev/null | awk -F: '$2 == "wifi" { print $1; exit }'; }

wait_online() { # $1 秒まで待つ
    local i=0
    while [ "$i" -lt "$1" ]; do online && return 0; sleep 2; i=$((i + 2)); done
    return 1
}

try_connect() { # ssid password
    local ssid=$1 pw=$2
    printf 'Connecting to "%s" ... ' "$ssid"
    if [ -n "$pw" ]; then
        nmcli --wait 30 device wifi connect "$ssid" password "$pw" >/dev/null 2>&1
    else
        nmcli --wait 30 device wifi connect "$ssid" >/dev/null 2>&1
    fi
    if wait_online 20; then echo "OK"; return 0; fi
    echo "failed"
    return 1
}

# USB などのドライブを、読み取り専用で /run/theta-media/N に付ける（Wi-Fi の一覧と追加パックを探すため。1 回だけ）
# Ventoy の USB から起動したときは、起動に使っている区画を Ventoy が使っていて直接は付けられないので、
# 親のディスクから区画の位置をずらして読む（loop・offset）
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
        # Ventoy は同じ区画を 2 つの名前（/dev/sda1 と /dev/mapper/sda1）で見せるので、UUID で 1 回だけ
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
media_dirs() { mount_media; cat "$MEDIA_LIST"; }

# USB などにある theta-wifi.txt を探す
wifi_files() {
    local d
    find / -maxdepth 4 \( -iname 'theta-wifi.txt' -o -iname 'wifi.txt' \) -path '/run/*' -not -path '/run/theta-media/*' 2>/dev/null
    while read -r d; do ls "$d"/theta-wifi.txt "$d"/wifi.txt 2>/dev/null || true; done < <(media_dirs)
}

wifi_from_files() {
    local f line ssid pw visible
    visible=$(nmcli -t -f SSID device wifi list --rescan yes 2>/dev/null | sort -u)
    for f in $(wifi_files | sort -u); do
        echo "Found Wi-Fi list: $f"
        while IFS= read -r line || [ -n "$line" ]; do
            line=${line%$'\r'}; line=${line#$'\xef\xbb\xbf'}   # Windows のメモ帳の改行と BOM
            case "$line" in ''|'#'*) continue ;; esac
            if [[ $line == *$'\t'* ]]; then ssid=${line%%$'\t'*}; pw=${line#*$'\t'}
            else ssid=${line%%,*}; pw=${line#*,}; [ "$pw" = "$line" ] && pw=""; fi
            ssid=$(printf '%s' "$ssid" | sed 's/^ *//; s/ *$//'); pw=$(printf '%s' "$pw" | sed 's/^ *//; s/ *$//')
            [ -n "$ssid" ] || continue
            printf '%s\n' "$visible" | grep -qxF -- "$ssid" || { echo "  \"$ssid\" is not in range"; continue; }
            try_connect "$ssid" "$pw" && return 0
        done < "$f"
    done
    return 1
}

wifi_menu() {
    local list n i choice ssid sec pw
    while true; do
        echo
        echo "Scanning Wi-Fi ..."
        mapfile -t list < <(nmcli -t -f SSID,SIGNAL,SECURITY device wifi list --rescan yes 2>/dev/null \
            | awk -F: '$1 != "" && !seen[$1]++' | head -n 20)
        n=${#list[@]}
        if [ "$n" -eq 0 ]; then echo "  (no networks found)"; fi
        for ((i = 0; i < n; i++)); do
            IFS=: read -r ssid sig sec <<< "${list[$i]}"
            printf '  %2d) %-32s %3s%%  %s\n' $((i + 1)) "$ssid" "$sig" "${sec:-open}"
        done
        echo "   r) scan again   h) hidden network   s) shell   (wired / phone USB tethering also works)"
        choice=$(ask "Choose a network: ")
        case "$choice" in
            r|"") online && return 0; continue ;;
            s) echo "Type exit to come back."; bash; online && return 0; continue ;;
            h) ssid=$(ask "SSID: "); sec="WPA" ;;
            *[!0-9]*) continue ;;
            *) [ "$choice" -ge 1 ] && [ "$choice" -le "$n" ] || continue
               IFS=: read -r ssid _ sec <<< "${list[$((choice - 1))]}" ;;
        esac
        pw=""
        if [ -n "$sec" ] && [ "$sec" != "--" ]; then
            read -r -s -p "Password for \"$ssid\": " pw; echo
        fi
        try_connect "$ssid" "$pw" && return 0
        warn "Could not connect. Check the password and try again."
    done
}

network() {
    step "1/5  Network"
    if wait_online 6; then echo "Already online."; return; fi
    if [ -n "$(wifi_dev)" ]; then
        nmcli radio wifi on >/dev/null 2>&1
        sleep 2
        wifi_from_files && return
        wifi_menu
    else
        echo "No Wi-Fi device found. Plug in a LAN cable or phone USB tethering."
        printf 'Waiting for the network (Ctrl+C for a shell) '
        until wait_online 10; do printf '.'; done
        echo " online."
    fi
}

# ── リポジトリと機種 ─────────────────────────────────────────────────────
fetch_repo() {
    step "2/5  Getting the Theta OS config from GitHub"
    echo "$REPO ($BRANCH)"
    until { rm -rf "$SRC"; git clone -q --depth 1 --branch "$BRANCH" "$REPO" "$SRC"; }; do
        warn "Could not download. Retrying in 5 seconds (Ctrl+C for a shell)"
        sleep 5
    done
    echo "OK: $(git -C "$SRC" log -1 --format='%h %cd' --date=short)"
}

has_dsi() { local f; for f in /sys/class/drm/*-DSI-*; do [ -e "$f" ] && return 0; done; return 1; }

guess_host() {
    local virt dmi
    virt=$(systemd-detect-virt 2>/dev/null || true)
    dmi="$(cat /sys/class/dmi/id/sys_vendor /sys/class/dmi/id/product_name 2>/dev/null | tr '\n' ' ')"
    case "$virt" in
        vmware) echo theta-vmware; return ;;
        oracle) echo theta-vbox; return ;;
        microsoft) echo theta-hyperv; return ;;
    esac
    if [[ $dmi == *MacBookAir5,* ]]; then echo theta-mba
    elif [[ ${dmi,,} == *gpd* && $dmi =~ P2|Pocket\ ?2 ]]; then echo theta-gpd
    elif has_dsi; then echo theta-gpd   # 縦向きの DSI の画面（Pocket 2 は DMI が Default string のことが多い）
    else echo theta-pc
    fi
}

HOST=""; KBD=""
choose_host() {
    step "3/5  Machine"
    local arch guess ids=() names=() notes=() kbs=() id a kb name note i def=1 choice
    arch=$(uname -m)
    guess=$(guess_host)
    while IFS=$'\t' read -r id a kb name note; do
        case "$id" in ''|'#'*) continue ;; esac
        [ "$a" = "$arch" ] || continue
        [ -d "$SRC/hosts/${id#theta-}" ] || continue
        ids+=("$id"); kbs+=("$kb"); names+=("$name"); notes+=("$note")
    done < "$SRC/hosts/list.tsv"
    [ "${#ids[@]}" -gt 0 ] || { warn "No machines for $arch in hosts/list.tsv"; exit 1; }
    for ((i = 0; i < ${#ids[@]}; i++)); do
        [ "${ids[$i]}" = "$guess" ] && def=$((i + 1))
    done
    echo "Detected: $(cat /sys/class/dmi/id/sys_vendor /sys/class/dmi/id/product_name 2>/dev/null | tr '\n' ' ')"
    for ((i = 0; i < ${#ids[@]}; i++)); do
        printf ' %s %d) %-22s %s\n' "$([ $((i + 1)) = "$def" ] && echo '*' || echo ' ')" $((i + 1)) "${names[$i]}" "${notes[$i]}"
    done
    while true; do
        choice=$(ask "Machine [Enter = $def]: ")
        choice=${choice:-$def}
        [[ $choice =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le "${#ids[@]}" ] && break
    done
    HOST=${ids[$((choice - 1))]}; KBD=${kbs[$((choice - 1))]}
    echo "-> $HOST (keyboard: $KBD)"
    # パスワードを、入れたあとと同じ配列で打てるように
    if [ "$KBD" = jp ]; then loadkeys jp106 >/dev/null 2>&1 || true; else loadkeys us >/dev/null 2>&1 || true; fi
}

# ── ディスク ─────────────────────────────────────────────────────────────
DISK=""
choose_disk() {
    step "4/5  Disk to install to"
    local live disks=() name size model tran rm type i def=0 choice bytes
    live=$(lsblk -no PKNAME "$(findmnt -no SOURCE /iso 2>/dev/null || true)" 2>/dev/null | head -n 1)
    while read -r name type rm bytes tran; do
        [ "$type" = disk ] || continue
        [[ $name =~ loop|zram|/sr[0-9]|mmcblk[0-9]+(boot|rpmb) ]] && continue
        [ "$name" = "/dev/${live:-none}" ] && continue
        lsblk -no LABEL "$name" 2>/dev/null | grep -qx Ventoy && continue   # 起動に使っている Ventoy の USB
        [ "$bytes" -ge 4000000000 ] 2>/dev/null || continue
        disks+=("$name")
        [ "$def" = 0 ] && [ "$rm" = 0 ] && [ "$bytes" -ge 20000000000 ] && def=${#disks[@]}
    done < <(lsblk -dpbno NAME,TYPE,RM,SIZE,TRAN)
    [ "${#disks[@]}" -gt 0 ] || { warn "No disk found."; exit 1; }
    [ "$def" = 0 ] && def=1
    for ((i = 0; i < ${#disks[@]}; i++)); do
        size=$(lsblk -dno SIZE "${disks[$i]}"); model=$(lsblk -dno MODEL "${disks[$i]}" | sed 's/ *$//'); tran=$(lsblk -dno TRAN "${disks[$i]}")
        printf ' %s %d) %-14s %8s  %s %s\n' "$([ $((i + 1)) = "$def" ] && echo '*' || echo ' ')" $((i + 1)) "${disks[$i]}" "$size" "${tran:-}" "${model:-}"
        lsblk -no NAME,SIZE,FSTYPE,LABEL "${disks[$i]}" | tail -n +2 | sed 's/^/        /'
    done
    while true; do
        choice=$(ask "Disk [Enter = $def]: ")
        choice=${choice:-$def}
        [[ $choice =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le "${#disks[@]}" ] && break
    done
    DISK=${disks[$((choice - 1))]}
}

# ── Windows と並べるか ───────────────────────────────────────────────────
# 選んだディスクに Windows（NTFS か BitLocker の区画と ESP）があり、空きが 30GB 以上あれば、残すか消すかを聞く
DUAL=0
choose_mode() {
    lsblk -no FSTYPE "$DISK" | grep -qiE '^(ntfs|bitlocker)$' || return 0
    local esp free gb ss
    esp=$(lsblk -lnpo PARTTYPE "$DISK" | grep -ci c12a7328-f81f-11d2-ba4b-00a0c93ec93b || true)
    free=$(sfdisk -F -q "$DISK" 2>/dev/null | awk 'NF >= 3 && $1 ~ /^[0-9]+$/ && $3 > b { b = $3 } END { print b + 0 }')
    ss=$(blockdev --getss "$DISK" 2>/dev/null || echo 512)
    gb=$((free / (1073741824 / ss)))
    step "Windows was found on $DISK"
    if [ "${esp:-0}" = 0 ] || [ "$gb" -lt 30 ]; then
        echo "  To keep Windows, first make free space in Windows:"
        echo "  Disk Management -> right-click C: -> Shrink Volume (30 GB or more, 60 GB recommended)."
        echo "  Free space now: ${gb} GB.  You can also erase the whole disk (Windows will be lost)."
        return 0
    fi
    echo "  1) Install next to Windows (keep Windows, use the ${gb} GB of free space)"
    echo "     A menu to choose Theta OS or Windows appears at startup."
    echo "  2) Erase the whole disk (Windows will be lost)"
    lsblk -no FSTYPE "$DISK" | grep -qi bitlocker && \
        warn "Windows uses BitLocker: keep the recovery key ready (Windows may ask for it once)."
    local c
    while true; do
        c=$(ask "Choose [Enter = 1]: ")
        case "${c:-1}" in 1) DUAL=1; return ;; 2) DUAL=0; return ;; esac
    done
}

# ── 追加パック（USB の theta-extras/。Office など、自分で入れたソフト）──────────────
# theta-extras/ID.tar.zst（ホームからの相対パスで固めたもの）と ID.txt（1 行目＝名前、2 行目＝説明）。
# 作るのは入れたあとの PC で theta-extra export（Office は theta-office2007 export）。番号で印を付け外しして選ぶ
EXTRAS=(); EXTRA_ON=()
choose_extras() {
    local d f i c name desc
    while read -r d; do
        for f in "$d"/theta-extras/*.tar.zst; do [ -f "$f" ] && EXTRAS+=("$f"); done
    done < <(media_dirs)
    [ "${#EXTRAS[@]}" -gt 0 ] || return 0
    for ((i = 0; i < ${#EXTRAS[@]}; i++)); do EXTRA_ON+=(1); done
    step "Extra apps on the USB"
    while true; do
        for ((i = 0; i < ${#EXTRAS[@]}; i++)); do
            f=${EXTRAS[$i]}; name=$(head -n 1 "${f%.tar.zst}.txt" 2>/dev/null || true); desc=$(sed -n 2p "${f%.tar.zst}.txt" 2>/dev/null || true)
            printf '  %2d) [%s] %-28s %6s  %s\n' $((i + 1)) "$([ "${EXTRA_ON[$i]}" = 1 ] && echo x || echo ' ')" \
                "${name:-$(basename "$f" .tar.zst)}" "$(du -h "$f" | cut -f1)" "$desc"
        done
        c=$(ask "Number to check/uncheck, a = all, n = none, Enter = OK: ")
        case "$c" in
            "") return 0 ;;
            a) for ((i = 0; i < ${#EXTRAS[@]}; i++)); do EXTRA_ON[i]=1; done ;;
            n) for ((i = 0; i < ${#EXTRAS[@]}; i++)); do EXTRA_ON[i]=0; done ;;
            *[!0-9]*) ;;
            *) if [ "$c" -ge 1 ] && [ "$c" -le "${#EXTRAS[@]}" ]; then
                   i=$((c - 1)); EXTRA_ON[i]=$((1 - EXTRA_ON[i]))
               fi ;;
        esac
        echo
    done
}
install_extras() { # 入れたばかりのシステム（/mnt）の kiwi のホームに展開する
    local i f home=/mnt/home/kiwi
    for ((i = 0; i < ${#EXTRAS[@]}; i++)); do
        [ "${EXTRA_ON[$i]}" = 1 ] || continue
        f=${EXTRAS[$i]}
        echo "Adding $(head -n 1 "${f%.tar.zst}.txt" 2>/dev/null || basename "$f") ..."
        if tar -C "$home" --zstd -xf "$f" --no-same-owner; then echo "  OK"; else warn "  Could not add $f"; fi
    done
    chown -R 1000:100 "$home"
}

# ── パスワード ───────────────────────────────────────────────────────────
PW=""
choose_password() {
    step "5/5  Password for the user kiwi"
    local a b
    while true; do
        read -r -s -p "Password (Enter = theta, change it later with passwd): " a; echo
        [ -z "$a" ] && { PW=""; return; }
        read -r -s -p "Again: " b; echo
        [ "$a" = "$b" ] && { PW=$a; return; }
        warn "They do not match."
    done
}

# ── 本体 ────────────────────────────────────────────────────────────────
trap 'echo; warn "Stopped. Run \"sudo theta-netinstall\" to start again."; exit 130' INT

[ "$(id -u)" = 0 ] || exec sudo -E "$0" "$@"
banner
network
fetch_repo
choose_host
choose_disk
choose_mode
choose_password
choose_extras

step "Ready"
echo "  Machine : $HOST"
if [ "$DUAL" = 1 ]; then
    echo "  Disk    : $DISK ($(lsblk -dno SIZE "$DISK"))  <- next to Windows (Windows is kept)"
else
    echo "  Disk    : $DISK ($(lsblk -dno SIZE "$DISK"))  <- everything on it will be ERASED"
fi
echo "  User    : kiwi"
for ((i = 0; i < ${#EXTRAS[@]}; i++)); do
    [ "${EXTRA_ON[$i]}" = 1 ] && echo "  Extra   : $(head -n 1 "${EXTRAS[$i]%.tar.zst}.txt" 2>/dev/null || basename "${EXTRAS[$i]}")"
done
WORD=ERASE; [ "$DUAL" = 1 ] && WORD=KEEP
while true; do
    c=$(ask "Type $WORD to install, or q to quit: ")
    [ "$c" = "$WORD" ] && break
    [ "$c" = q ] && { echo "Nothing was changed."; exit 0; }
done

if [ "$DRY" = 1 ]; then
    echo "(dry run) would run: THETA_HOST=$HOST THETA_DISK=$DISK THETA_DUALBOOT=$DUAL sh $SRC/scripts/install.sh"
    exit 0
fi

set -o pipefail
if printf '%s\n' "$PW" | THETA_HOST="$HOST" THETA_DISK="$DISK" THETA_DUALBOOT="$DUAL" THETA_FORCE=1 THETA_YES=1 THETA_NO_POWEROFF=1 \
    THETA_PASSWORD_STDIN=1 THETA_LANG=en THETA_SRC="$SRC" THETA_REPO="$REPO" \
    sh "$SRC/scripts/install.sh" 2>&1 | tee /tmp/theta-install.log; then
    if [ "${#EXTRAS[@]}" -gt 0 ]; then step "Adding the extra apps"; install_extras; sync; fi
    step "Theta OS is installed"
    echo "  Log in as kiwi$([ -z "$PW" ] && echo ' / password theta (change it with passwd)')."
    ask "Remove the USB stick, then press Enter to restart: " >/dev/null
    reboot
else
    warn "The install failed. The log is /tmp/theta-install.log (last lines below)."
    tail -n 15 /tmp/theta-install.log
    echo "Run \"sudo theta-netinstall\" to try again."
    exit 1
fi
