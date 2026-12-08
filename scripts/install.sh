#!/bin/sh
# Theta OS の自動インストール（NixOS のインストール用 ISO の中で、root で動かす）
#
#   sudo loadkeys jp106
#   curl -L https://raw.githubusercontent.com/kiwiman0706-beep/theta-os-by-nix/main/scripts/install.sh | sudo sh
#
# やること：空のディスクを探す → 消してパーティションを作る → この PC 用のハードウェア設定を作る
#           → GitHub の設定でインストール → 設定一式をユーザーのホームに置く → 電源を切る
# 変えたいとき：THETA_HOST（初めは theta-vmware）、THETA_DISK（初めは自動）、THETA_FORCE=1（中身のあるディスクでも消す）
# LiveUSB のインストーラー（theta-install）から使うとき：THETA_YES=1（10 秒待たない）、THETA_NO_POWEROFF=1（最後に電源を切らない）、
#   THETA_PASSWORD_STDIN=1（最初の 1 行をパスワードとして読み、入れた後のユーザーに付ける）
# netinstall の USB（theta-netinstall）から使うとき：THETA_LANG=en（文字の画面は日本語を出せないので英語で）、
#   THETA_SRC=<取ってきたリポジトリ>（もう一度 clone しない）
set -eu

HOST="${THETA_HOST:-theta-vmware}"
REPO="${THETA_REPO:-https://github.com/kiwiman0706-beep/theta-os-by-nix}"
USER_NAME="${THETA_USER:-kiwi}"
WORK=/tmp/theta

say() { printf '\n\033[1;33m== %s\033[0m\n' "$*"; }
# 日本語と英語（THETA_LANG=en のとき英語）。LiveUSB のインストーラーは日本語の「== 」の行で進み具合を読む
L() { if [ "${THETA_LANG:-ja}" = en ]; then printf '%s' "$2"; else printf '%s' "$1"; fi; }
git_() { if command -v git >/dev/null 2>&1; then git "$@"; else nix-shell -p git --run "git $*"; fi; }
die() { printf '\n\033[1;31m!! %s\033[0m\n' "$*" >&2; exit 1; }

[ "$(id -u)" = 0 ] || die "$(L 'root で動かしてください（... | sudo sh）' 'Run as root (... | sudo sh)')"
[ -d /iso ] || [ -e /etc/NIXOS ] || die "$(L 'NixOS のインストール用 ISO の中で動かしてください' 'Run this inside the NixOS installer ISO')"

# パスワード（インストーラーから渡されたときだけ。画面にもログにも出さない）
PASSWORD=""
if [ "${THETA_PASSWORD_STDIN:-0}" = 1 ]; then
    IFS= read -r PASSWORD || true
    exec </dev/null # この先のコマンドが入力を待って止まらないように
fi

# ── ディスクを選ぶ（取り外しできない最初のディスク）
if [ -n "${THETA_DISK:-}" ]; then
    DISK="$THETA_DISK"
else
    # 起動に使っている USB メモリ（取り外しできないと名乗るものもある）と、eMMC のおまけの領域（boot0・rpmb）は除く
    LIVE=$(lsblk -no PKNAME "$(findmnt -no SOURCE /iso 2>/dev/null || true)" 2>/dev/null | head -n 1)
    DISK=$(lsblk -dpno NAME,TYPE,RM | awk '$2 == "disk" && $3 == "0" { print $1 }' \
        | grep -vE 'loop|zram|sr|mmcblk[0-9]+(boot|rpmb)' | grep -vx "/dev/${LIVE:-none}" | head -n 1)
fi
[ -n "$DISK" ] && [ -b "$DISK" ] || die "$(L 'インストール先のディスクが見つかりません' 'No disk to install to')"
case "$DISK" in
    *nvme*|*mmcblk*) PART="${DISK}p" ;;
    *) PART="$DISK" ;;
esac

# 前にこのスクリプトが途中まで作ったもの（nixos と boot のラベル）だけなら、やり直しとして進める
umount -R /mnt 2>/dev/null || true
labels=$(lsblk -no LABEL "$DISK" | grep . | sort | tr '\n' ' ')
if lsblk -no NAME "$DISK" | tail -n +2 | grep -q . && [ "${THETA_FORCE:-0}" != 1 ]; then
    if [ "$labels" = "boot nixos " ]; then
        say "$(L '前回の途中までのインストールが残っています。やり直します' 'Found an unfinished install. Starting over')"
    else
        lsblk -o NAME,SIZE,FSTYPE,LABEL "$DISK"
        die "$(L "$DISK にはもうパーティションがあります。消してよければ THETA_FORCE=1 を付けて動かしてください" "$DISK already has partitions. Run with THETA_FORCE=1 to erase it")"
    fi
fi

say "$(L "インストール先: $DISK（$(lsblk -dno SIZE "$DISK")）  ホスト: $HOST" "Disk: $DISK ($(lsblk -dno SIZE "$DISK"))  Host: $HOST")"
if [ "${THETA_YES:-0}" != 1 ]; then
    L "このディスクの中身はすべて消えます。やめるなら 10 秒以内に Ctrl+C" "Everything on this disk will be erased. Press Ctrl+C within 10 seconds to stop"; echo
    i=10; while [ $i -gt 0 ]; do printf '%s ' $i; sleep 1; i=$((i - 1)); done; echo
fi

# ── ネットにつながるまで待つ
say "$(L 'ネットワークを確認' 'Checking the network')"
n=0
until curl -sf https://cache.nixos.org/nix-cache-info >/dev/null 2>&1; do
    n=$((n + 1)); [ $n -gt 30 ] && die "$(L 'ネットにつながりません（VM のネットワーク設定を確認）' 'No internet connection')"
    sleep 2
done

# ── パーティション
say "$(L 'パーティションを作る' 'Partitioning')"
wipefs -af "$DISK" >/dev/null
parted -s "$DISK" -- mklabel gpt \
    mkpart ESP fat32 1MB 512MB set 1 esp on \
    mkpart root ext4 512MB 100%
udevadm settle
mkfs.fat -F 32 -n boot "${PART}1" >/dev/null
mkfs.ext4 -q -F -L nixos "${PART}2"
udevadm settle
mount /dev/disk/by-label/nixos /mnt
mkdir -p /mnt/boot
mount -o umask=077 /dev/disk/by-label/boot /mnt/boot

# ── この PC 用のハードウェア設定と、設定一式
say "$(L 'ハードウェア設定を作り、GitHub から設定を取ってくる' 'Detecting hardware and getting the config from GitHub')"
nixos-generate-config --root /mnt >/dev/null
export NIX_CONFIG="experimental-features = nix-command flakes"
rm -rf "$WORK"
if [ -n "${THETA_SRC:-}" ] && [ -d "$THETA_SRC/.git" ]; then
    cp -a "$THETA_SRC" "$WORK"
else
    git_ clone --depth 1 "$REPO" "$WORK"
fi
HOSTDIR="$WORK/hosts/${HOST#theta-}"
[ -d "$HOSTDIR" ] || die "$(L "ホスト $HOST の設定がありません（$HOSTDIR）" "No config for host $HOST ($HOSTDIR)")"
cp /mnt/etc/nixos/hardware-configuration.nix "$HOSTDIR/hardware-configuration.nix"
git_ -C "$WORK" add -A

# ── インストール（root のパスワードは作らない。kiwi が sudo を使う）
say "$(L 'インストール（ダウンロードが多いので、回線次第で 10〜30 分以上かかります）' 'Installing (lots of downloads: 10-30+ minutes depending on the connection)')"
nixos-install --flake "$WORK#$HOST" --no-root-passwd

# ── 設定一式をユーザーのホームに置く（rebuild コマンドがここを使う）
say "$(L "設定一式を /home/$USER_NAME/theta-os-by-nix に置く" "Copying the config to /home/$USER_NAME/theta-os-by-nix")"
mkdir -p "/mnt/home/$USER_NAME"
rm -rf "/mnt/home/$USER_NAME/theta-os-by-nix"
cp -a "$WORK" "/mnt/home/$USER_NAME/theta-os-by-nix"
chown -R 1000:100 "/mnt/home/$USER_NAME"

if [ -n "$PASSWORD" ]; then
    say "$(L 'パスワードを付ける' 'Setting the password')"
    printf '%s:%s\n' "$USER_NAME" "$PASSWORD" | nixos-enter --root /mnt -c chpasswd >/dev/null 2>&1 \
        || L "パスワードを付けられませんでした。初めは theta で入り、passwd で変えてください" "Could not set the password. Log in with theta and change it with passwd"
fi

if [ "${THETA_NO_POWEROFF:-0}" = 1 ]; then
    sync
    say "$(L '完了' 'Done')"
    exit 0
fi

say "完了。電源を切ります（PowerShell の続きが ISO を外して起動し直します）"
echo "ログイン：ユーザー $USER_NAME / パスワード theta（入ったらすぐ passwd で変更）"
sync
sleep 5
poweroff
