# GPD Pocket 2（7 インチ 1920×1200・Intel Core m3-7Y30・メモリ 8 GB・eMMC 128 GB・US 配列）
# インストール：README の「GPD Pocket 2 に入れる」
{ lib, pkgs, ... }:
{
  imports = [ ./hardware-configuration.nix ];
  # 起動の紋章をすぐ出す（Intel の画面ドライバーを最初の段階で読む。無いと紋章が出るまで文字の画面が見える）
  boot.initrd.kernelModules = [ "i915" ];

  # ── 画面：縦向きの部品を横にして使っているので、Hyprland・ログイン画面・タッチパネルを回す
  #    上下が逆さまに映ったら transform を 1 ↔ 3 に入れ替えて rebuild
  #    文字の画面（起動中・TTY）は、Linux が機種を見分けて自動で回す
  theta.panel = {
    outputs = [ "DSI-1" "eDP-1" ];
    transform = 1;
    scale = 1.5;      # 7 インチで 1920×1200 なので 1.5 倍（論理 1280×800）。バーはこの幅に合わせて詰まる
  };
  theta.keyboard = "us";

  # ── 部品
  hardware.enableRedistributableFirmware = true; # 無線 LAN（Broadcom）・Bluetooth のファームウェア
  hardware.cpu.intel.updateMicrocode = true;
  hardware.graphics.extraPackages = [ pkgs.intel-media-driver ]; # 動画の再生を GPU で（省電力）
  environment.sessionVariables.LIBVA_DRIVER_NAME = "iHD";
  hardware.bluetooth.enable = true;
  services.blueman.enable = true;
  services.fwupd.enable = true;

  # ── 電池と熱
  services.thermald.enable = true;
  services.power-profiles-daemon.enable = true;  # 省電力・バランス・性能の切り替え（powerprofilesctl）
  services.upower.enable = true;                   # バーの電池表示
  services.logind.settings.Login.HandleLidSwitch = "suspend";

  # ── 保存容量（eMMC 128 GB）とメモリ（8 GB）
  boot.loader.systemd-boot.configurationLimit = lib.mkForce 4; # 起動メニューに残す古い版
  nix.gc.options = lib.mkForce "--delete-older-than 5d";
  nix.settings.auto-optimise-store = true;                     # 同じ中身のファイルを 1 つにまとめる
  services.fstrim.enable = true;
  zramSwap.enable = true;                                       # メモリを圧縮して実質的に増やす
}
