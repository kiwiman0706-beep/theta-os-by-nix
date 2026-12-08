# LiveUSB：USB から起動して、入れずに Theta OS を試す（いろいろな PC で）。作り方と書き込み方は README の「LiveUSB」
#   起動するとそのままデスクトップに入る（ユーザー kiwi、パスワード theta）。変更は電源を切ると消える
#   気に入ったら、この中から入れられる（ようこそ画面・START の「Theta OS をインストール」）
{ config, lib, pkgs, modulesPath, vars, ... }:
{
  imports = [
    "${modulesPath}/installer/cd-dvd/iso-image.nix"
    "${modulesPath}/profiles/all-hardware.nix" # いろいろな PC の部品のドライバーを最初の段階から
  ];

  # 絵・3D・動画・音楽のアプリは入れない（ISO が大きくなりすぎる。入れたあとの Theta OS には入る）
  theta.creative = false;

  # ── ISO の作り
  image.baseName = lib.mkForce "theta-os-live-${config.system.nixos.label}-${pkgs.stdenv.hostPlatform.system}";
  isoImage = {
    volumeID = "THETA_OS_LIVE";
    makeEfiBootable = true;  # ふつうの PC・Mac（Intel）
    makeUsbBootable = true;  # 古い PC（BIOS）
    squashfsCompression = "zstd -Xcompression-level 15";
    appendToMenuLabel = " Theta OS Live";
  };
  # 起動メニューは ISO が自分で持つ（ふだんの systemd-boot の設定は使わない）
  boot.loader.systemd-boot.enable = lib.mkForce false;
  boot.loader.efi.canTouchEfiVariables = lib.mkForce false;
  boot.loader.timeout = lib.mkForce 5;

  # ── 部品：無線 LAN などのファームウェアは全部。NVIDIA は中の nouveau で（遅いが映る）
  hardware.enableRedistributableFirmware = true;
  hardware.cpu.intel.updateMicrocode = true;
  hardware.cpu.amd.updateMicrocode = true;
  # 古い Mac（Broadcom）の無線 LAN は中の brcmsmac・b43 で。VM の中で起動したときの手助けも入れておく
  virtualisation.vmware.guest.enable = pkgs.stdenv.hostPlatform.isx86_64;
  virtualisation.hypervGuest.enable = true;
  services.qemuGuest.enable = true;
  services.spice-vdagentd.enable = true;

  # ── そのままデスクトップへ（ログイン画面を飛ばす。ロック・ログアウトしたら kiwi / theta で入る）
  services.greetd.settings.initial_session = {
    user = vars.userName;
    command = "sh -c 'exec ${config.programs.hyprland.package}/bin/start-hyprland >/dev/null 2>&1'";
  };
  users.users.${vars.userName}.initialPassword = lib.mkForce "theta";
  security.sudo.wheelNeedsPassword = false; # 試すだけの環境なので、sudo でパスワードを聞かない

  # ── 試すだけなので、重いもの・入れた後に意味があるものは外す（ISO を小さく、起動を軽く）
  system.autoUpgrade.enable = lib.mkForce false;
  nix.gc.automatic = lib.mkForce false;
  programs.steam.enable = lib.mkForce false;
  programs.gamemode.enable = lib.mkForce false;
  programs.artcraft.enable = lib.mkForce false;
  virtualisation.waydroid.enable = lib.mkForce false;
  services.flatpak.enable = lib.mkForce false;   # ストアから入れても電源を切ると消えるので
  systemd.services.flathub.enable = false;

  # ── この PC に入れる：インストーラー（theta-install）。起動するとようこそ画面（試す／入れる）が出る。START にもある
  environment.systemPackages = with pkgs; [
    (callPackage ../../pkgs/theta-installer { userName = vars.userName; })
    gparted parted dosfstools e2fsprogs btrfs-progs # 手で区切るときの道具
  ];
  home-manager.users.${vars.userName}.wayland.windowManager.hyprland.settings = let
    rotatePanel = pkgs.writeShellScript "theta-live-rotate" ''
      m=$(${config.programs.hyprland.package}/bin/hyprctl monitors -j | ${pkgs.jq}/bin/jq -r \
        '.[] | select((.name | test("^(DSI|eDP)")) and .height > .width) | .name' | head -n1)
      [ -n "$m" ] || exit 0
      ${config.programs.hyprland.package}/bin/hyprctl --batch "keyword monitor $m,preferred,auto,1.5,transform,3 ; keyword input:touchdevice:transform 3"
    '';
  in {
    exec-once = [
      # 内蔵の画面が縦向きの部品（GPD Pocket 2 など）なら、横にして 1.5 倍に（入れたあとは hosts/<機種> の theta.panel が同じことをする）
      "${rotatePanel}"
      "sleep 3 && /run/current-system/sw/bin/theta-install"
    ];
    windowrule = [
      "float on, match:title ^(Theta OS をインストール)$"
      "center on, match:title ^(Theta OS をインストール)$"
    ];
  };
}
