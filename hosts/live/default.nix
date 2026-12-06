# LiveUSB：USB から起動して、入れずに Theta OS を試す（いろいろな PC で）。作り方と書き込み方は README の「LiveUSB」
#   起動するとそのままデスクトップに入る（ユーザー kiwi、パスワード theta）。変更は電源を切ると消える
#   気に入ったら、この中から入れられる（README の「LiveUSB から入れる」）
{ config, lib, pkgs, modulesPath, vars, ... }:
{
  imports = [
    "${modulesPath}/installer/cd-dvd/iso-image.nix"
    "${modulesPath}/profiles/all-hardware.nix" # いろいろな PC の部品のドライバーを最初の段階から
  ];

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

  # 入れるときに使う道具（ディスクの区切り）
  environment.systemPackages = with pkgs; [ gparted parted dosfstools e2fsprogs btrfs-progs ];
}
