# ふつうの Linux としての土台：アプリの入れ方（Flatpak）・プリンタ・ファームウェア・メモリ・端末間の送り合い
{ config, lib, pkgs, vars, ... }:
let
  real = !config.theta.isVM; # 実機だけのもの（Bluetooth・ファームウェアの更新）
in
{
  # ── アプリを入れる：Nix に無い・更新が遅いアプリは Flathub から（ストアは Bazaar。Flathub だけを扱う軽いストア）
  services.flatpak.enable = true;
  xdg.portal = {
    enable = true;
    extraPortals = [ pkgs.xdg-desktop-portal-gtk ]; # ファイルを選ぶ窓・設定の読み取り（Hyprland の portal は画面共有）
    config.hyprland.default = [ "hyprland" "gtk" ];
  };
  systemd.services.flathub = {
    description = "Flathub を Flatpak の入手先に足す";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    path = [ pkgs.flatpak ];
    script = "flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo";
    serviceConfig = { Type = "oneshot"; Restart = "on-failure"; RestartSec = 120; };
  };

  # ── Nix の道具：nh（rebuild の進み具合と、何の版が変わったかの一覧）・comma（`, コマンド` で入っていないものを一度だけ）
  programs.nh = {
    enable = true;
    flake = "/home/${vars.userName}/theta-os-by-nix";
  };
  programs.nix-index-database.comma.enable = true;
  programs.command-not-found.enable = false; # 「見つからないコマンドはどのパッケージに？」は nix-index が答える

  # ── メモリ：足りなくなったら固まる前に、一番重いアプリだけを止める
  systemd.oomd = {
    enable = true;
    enableRootSlice = true;
    enableSystemSlice = true;
    enableUserSlices = true;
  };
  zramSwap.enable = lib.mkDefault true; # メモリを圧縮して実質的に増やす
  services.fstrim.enable = lib.mkDefault true;

  # ── 部品：ファームウェアの更新（fwupdmgr）・Bluetooth
  services.fwupd.enable = lib.mkDefault real;
  hardware.bluetooth.enable = lib.mkDefault real;
  services.blueman.enable = lib.mkDefault real;

  # ── プリンタ：同じ LAN のプリンタを自動で見つける（設定は「プリンタ」アプリか http://localhost:631）
  services.printing.enable = true;
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    openFirewall = true;
  };

  # ── 端末間：LocalSend（AirDrop のように、同じ LAN のスマホ・PC と送り合う。iPhone・Android・Windows・Mac にもある）
  programs.localsend = {
    enable = true;
    openFirewall = true;
  };

  environment.systemPackages = with pkgs; [
    bazaar                # アプリのストア（Flathub）
    mission-center        # タスクマネージャー（CPU・メモリ・GPU・ディスク・動いているアプリ）
    system-config-printer # プリンタの設定
  ] ++ lib.optionals pkgs.stdenv.hostPlatform.isx86_64 [
    gearlever             # AppImage を START に並べる・更新する
  ];
}
