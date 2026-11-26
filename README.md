# Theta OS by Nix

kiwi の NixOS 設定です。GitHub のこのリポジトリが「OS の設計図」になっていて、PC 側はここを読んで同じ環境を組み立てます。

- 見た目: **Hyprland**（タイル型ウィンドウマネージャ）+ Waybar + Rofi + Kitty。配色は **Stylix** で **Nord** に統一（壁紙もビルド時に自動生成）
- 日本語: `ja_JP.UTF-8`、Noto CJK フォント、**fcitx5 + Mozc**（半角/全角 または Ctrl+Space で切替）
- 開発: Git / gh / Vim / VS Code / Python 3.12 / Node.js 24 (LTS)
- メディア: ffmpeg / ImageMagick / Tesseract（日本語・縦書き）/ yt-dlp / jq / HandBrake / mpv
- 自動更新: 毎日 4:00 ごろ GitHub の `main` を取り込んで反映

## ホスト

| 名前 | 用途 | CPU |
|---|---|---|
| `theta-vbox` | Windows + VirtualBox | x86_64 |
| `theta-utm` | Mac (Apple Silicon) + UTM | aarch64 |
| `theta-pc` | 将来の実機 PC | x86_64 |

ホスト名 `theta`・ユーザー名 `kiwi` は `flake.nix` の `vars` で変えられます。

## ファイル構成

```
flake.nix                  入口。ホスト一覧と使う部品 (nixpkgs / home-manager / stylix)
modules/system/            OS 全体の設定
  base.nix                 ユーザー・ブート・ネットワーク・音・Nix の設定
  japanese.nix             日本語ロケール・フォント・Mozc
  desktop.nix              Hyprland とログイン画面 (tuigreet)
  theme.nix                Stylix (Nord・フォント・カーソル・壁紙生成)
  dev.nix / media.nix      ソフト一覧
  auto-upgrade.nix         GitHub からの自動更新
modules/home/              ユーザー (kiwi) の設定 (Home Manager)
  hyprland.nix             キー操作・アニメーション・角丸・ぼかし・画面ロック
  waybar.nix               上部バー
  apps.nix                 ターミナル・ランチャー・通知・Firefox
  shell.nix                zsh + starship とコマンド類
hosts/<名前>/              マシンごとの差分と hardware-configuration.nix
```

---

## インストール手順（仮想マシン）

### 1. ISO を用意
<https://nixos.org/download/> の **Minimal ISO** を落とします。
- VirtualBox (Windows) → **x86_64** 版
- UTM (Apple Silicon Mac) → **aarch64 (ARM)** 版

### 2. 仮想マシンを作る

**VirtualBox**
- メモリ 4GB 以上（8GB 推奨）、CPU 2 コア以上、ディスク 40GB 以上
- システム → **EFI を有効化**
- ディスプレイ → グラフィックコントローラー **VMSVGA**、**3D アクセラレーション 有効**、ビデオメモリ最大

**UTM**
- 「Virtualize」→ Linux、メモリ 4GB 以上、ディスク 40GB 以上
- 作成後の設定で Display → **virtio-gpu-gl-pci (GPU Supported)**

### 3. ISO から起動してパーティションを作る

起動したら `sudo -i` で root になり、ディスク名を確認します（VirtualBox は `/dev/sda`、UTM は `/dev/vda` が多い）。

```sh
lsblk
DISK=/dev/sda   # UTM なら /dev/vda

parted $DISK -- mklabel gpt
parted $DISK -- mkpart ESP fat32 1MB 512MB
parted $DISK -- set 1 esp on
parted $DISK -- mkpart root ext4 512MB 100%

# NVMe ディスク (/dev/nvme0n1) の場合だけ ${DISK}p1 / ${DISK}p2 に読み替え
mkfs.fat -F 32 -n boot ${DISK}1
mkfs.ext4 -L nixos ${DISK}2

mount /dev/disk/by-label/nixos /mnt
mkdir -p /mnt/boot
mount -o umask=077 /dev/disk/by-label/boot /mnt/boot
```

### 4. このリポジトリからインストール

```sh
nixos-generate-config --root /mnt          # /mnt/etc/nixos/hardware-configuration.nix ができる
nix-shell -p git
git clone https://github.com/kiwiman0706-beep/theta-os-by-nix /tmp/theta
cp /mnt/etc/nixos/hardware-configuration.nix /tmp/theta/hosts/vbox/   # UTM なら hosts/utm/
cd /tmp/theta && git add -A
nixos-install --flake .#theta-vbox      # UTM なら .#theta-utm
reboot
```

> リポジトリが非公開の場合は、`git clone https://<GitHubのトークン>@github.com/...` のようにトークン付きで clone してください。

### 5. 初回ログイン後

1. ログイン画面でユーザー `kiwi`、パスワード `theta`、セッションに **Hyprland** を選ぶ
2. `Super + Enter` でターミナルを開き、すぐに **`passwd` でパスワードを変更**
3. 実機用の hardware-configuration.nix を GitHub に反映：

```sh
gh auth login
git clone https://github.com/kiwiman0706-beep/theta-os-by-nix ~/theta-os-by-nix
cd ~/theta-os-by-nix
cp /etc/nixos/hardware-configuration.nix hosts/vbox/    # UTM なら hosts/utm/
nix flake lock          # バージョンを固定する flake.lock を作る
git add -A && git commit -m "vbox: 実機の hardware-configuration を反映" && git push
```

## 普段の使い方

- **GitHub で設定を書き換える** → 翌朝 4:00 ごろ自動で反映
- **今すぐ反映**: `sudo nixos-rebuild switch --flake github:kiwiman0706-beep/theta-os-by-nix#theta-vbox --refresh`
- **手元のクローンで試す**: `~/theta-os-by-nix` を編集して `rebuild`（zsh のエイリアス）
- **元に戻す**: 起動メニューで前の世代を選ぶ、または `sudo nixos-rebuild switch --rollback`
- **ソフトを更新**: `nix flake update` → commit → push

> 自動更新は GitHub の**既定ブランチ（main）**を読みます。非公開リポジトリの場合は、root の `~/.config/nix/nix.conf` に `access-tokens = github.com=<トークン>` を書く必要があります（トークンはこのリポジトリにコミットしないこと）。

## キー操作（Super = Windows キー / Mac の Command）

| キー | 動作 |
|---|---|
| Super + Enter | ターミナル (Kitty) |
| Super + D | アプリランチャー (Rofi) |
| Super + E | ファイル (Nautilus) |
| Super + Q | ウィンドウを閉じる |
| Super + F | 全画面 |
| Super + V | フローティング切替 |
| Super + 矢印 / Super + Shift + 矢印 | フォーカス移動 / ウィンドウ移動 |
| Super + 1〜9 / Super + Shift + 1〜9 | ワークスペース切替 / ウィンドウを送る |
| Super + マウス左/右ドラッグ | ウィンドウ移動 / サイズ変更 |
| Super + Ctrl + L | 画面ロック |
| Super + Shift + V | クリップボード履歴 |
| Print / Shift + Print | 範囲スクショ / 全画面スクショ（クリップボードへ） |
| Super + Shift + E | ログアウト |

## 見た目をいじるには

- 配色: `modules/system/theme.nix` の `nord.yaml` を `catppuccin-mocha.yaml`、`tokyo-night-dark.yaml`、`gruvbox-dark-hard.yaml` などに変える
- 壁紙: 同じファイルの `image = wallpaper;` を `image = ./wallpaper.jpg;` のように好きな画像に
- 角丸・余白・アニメーション: `modules/home/hyprland.nix` の `decoration` / `general` / `animations`
- VM ではぼかし (blur) を自動でオフにしています（`theta.isVM`）。実機 PC ではオンになります

## トラブル時

- **Hyprland が真っ黒 / すぐ落ちる (VM)**: 3D アクセラレーション（UTM は GPU Supported）を確認してください。ログイン画面で `Ctrl+Alt+F2` を押すと TTY に入れて、そこで設定を直せます
- **キー配列が違う**: `modules/home/hyprland.nix` の `kb_layout = "jp"` と `modules/system/japanese.nix` の `console.keyMap` を `us` に
