# GPD Pocket 2（7 インチ 1920×1200・Intel Core m3-7Y30・メモリ 8 GB・eMMC 128 GB・US 配列）
# インストール：README の「GPD Pocket 2 に入れる」
{ lib, pkgs, ... }:
{
  imports = [ ./hardware-configuration.nix ];
  # 起動の紋章をすぐ出す（Intel の画面ドライバーを最初の段階で読む。無いと紋章が出るまで文字の画面が見える）
  boot.initrd.kernelModules = [ "i915" ];

  # ── 画面：縦向きの部品を横にして使っているので、Hyprland・ログイン画面・タッチパネルを回す
  #    上下が逆さまに映ったら transform を 1 ↔ 3 に入れ替えて rebuild（実機では 3 が正しかった。1 だと逆さま）
  theta.panel = {
    outputs = [ "DSI-1" "eDP-1" ];
    transform = 3;
    # Niri はカーネルの panel_orientation（下の video=…）を自分でも足すので、ここで回すと二重に回って縦になる → 回さない
    niriTransform = 0;
    scale = 1.5;      # 7 インチで 1920×1200 なので 1.5 倍（論理 1280×800）。バーはこの幅に合わせて詰まる
  };
  # 起動の紋章（Plymouth）と文字の画面（TTY）も横に。Linux の機種の見分け（DMI）が当たらず縦のままだったので、
  # 画面の部品（eDP-1）の向きを直接伝える（右が上 = 時計回りに 90° 回して見る）
  boot.kernelParams = [ "video=eDP-1:panel_orientation=right_side_up" ]; # 実機の画面の部品は eDP-1（DSI-1 は無く、効いていなかった）
  theta.keyboard = "us";
  # タッチパッドが無いので、タッチパネルを 3〜4 本指で払って列・デスクトップを動かす（modules/system/touch-gestures.nix）
  theta.touchGestures = true;
  # NAS（Synology）の共有フォルダを Tailscale 越しに ~/NAS へ（パスワードのファイルは modules/system/nas.nix の先頭）
  theta.nas.host = "flag-1";

  # ── 部品
  hardware.enableRedistributableFirmware = true; # 無線 LAN（Broadcom）・Bluetooth のファームウェア
  hardware.cpu.intel.updateMicrocode = true;
  hardware.graphics.extraPackages = [ pkgs.intel-media-driver ]; # 動画の再生を GPU で（省電力）
  environment.sessionVariables.LIBVA_DRIVER_NAME = "iHD";

  # ── 電池と熱
  services.thermald.enable = true;
  services.power-profiles-daemon.enable = true;  # 省電力・バランス・性能の切り替え（powerprofilesctl）
  services.upower.enable = true;                   # バーの電池表示
  services.logind.settings.Login.HandleLidSwitch = "suspend";

  # ── 保存容量（eMMC 128 GB）とメモリ（8 GB）
  boot.loader.systemd-boot.configurationLimit = lib.mkForce 4; # 起動メニューに残す古い版
  nix.gc.options = lib.mkForce "--delete-older-than 5d";
  nix.settings.auto-optimise-store = true;                     # 同じ中身のファイルを 1 つにまとめる
}
