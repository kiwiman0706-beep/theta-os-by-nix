# MacBook Air 13 インチ Mid 2012（MacBookAir5,2：1440×900・Intel Core i5/i7 Ivy Bridge・HD Graphics 4000
#   ・メモリ 8 GB・SSD・JIS 配列）
# インストール：README の「MacBook Air (2012) に入れる」
{ config, lib, pkgs, ... }:
{
  imports = [ ./hardware-configuration.nix ];
  # 起動の紋章をすぐ出す（Intel の画面ドライバーを最初の段階で読む。無いと紋章が出るまで文字の画面が見える）
  boot.initrd.kernelModules = [ "i915" ];

  theta.keyboard = "jp";

  # ── キーボード：英数 → 日本語入力を切る、かな → 入れる（Mac と同じ）
  #    Linux では 英数 = Hangul_Hanja、かな = Hangul というキーとして届く
  i18n.inputMethod.fcitx5.settings.globalOptions = {
    "Hotkey/ActivateKeys"."0" = "Hangul";
    "Hotkey/DeactivateKeys"."0" = "Hangul_Hanja";
  };
  # 上の段は Mac と同じく明るさ・音量など。F1〜F12 は fn を押しながら
  boot.extraModprobeConfig = "options hid_apple fnmode=1";

  # ── 部品
  hardware.enableRedistributableFirmware = true; # 無線 LAN（Broadcom BCM43224。中の brcmsmac で動く）・Bluetooth
  hardware.cpu.intel.updateMicrocode = true;
  hardware.graphics.extraPackages = [ pkgs.intel-vaapi-driver ]; # 動画の再生を GPU で（Ivy Bridge は i965）
  environment.sessionVariables.LIBVA_DRIVER_NAME = "i965";
  hardware.bluetooth.enable = true;
  services.blueman.enable = true;
  boot.kernelModules = [ "applesmc" ];          # ファン・温度・キーボードの明かり
  # インストール時の自動設定（hardware-configuration.nix）が Broadcom 純正の wl を選ぶことがある。
  # nixpkgs では「古い」印が付いていて組み立てが止まるので、これだけ許す。wl を使うときは中の別ドライバーを止める
  nixpkgs.config.allowInsecurePredicate = p: lib.hasPrefix "broadcom-sta" (lib.getName p);
  boot.blacklistedKernelModules = lib.mkIf (builtins.elem "wl" config.boot.kernelModules) [ "b43" "bcma" "brcmsmac" "ssb" ];

  # ── 電池と熱
  services.mbpfan.enable = true;                 # Mac のファンを温度に合わせて回す
  services.thermald.enable = true;
  services.power-profiles-daemon.enable = true;  # 省電力・バランス・性能の切り替え（powerprofilesctl）
  services.upower.enable = true;                 # バーの電池表示
  services.logind.settings.Login.HandleLidSwitch = "suspend";

  # ── 保存容量（SSD 128〜256 GB）とメモリ（8 GB）
  boot.loader.systemd-boot.configurationLimit = lib.mkForce 5;
  nix.settings.auto-optimise-store = true;
  services.fstrim.enable = true;
  zramSwap.enable = true;
}
