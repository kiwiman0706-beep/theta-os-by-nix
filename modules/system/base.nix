{ config, lib, pkgs, vars, ... }:
let
  # Windows と並べて入れた PC（scripts/install.sh の THETA_DUALBOOT=1）。
  # Windows の起動用の区画（ESP。100MB と小さい）を /efi に、Theta OS の起動の区画（XBOOTLDR）を /boot に付けている
  # → hardware-configuration.nix に /efi があれば、そうだと分かる
  dualBoot = config.fileSystems ? "/efi";
in
{
  networking.hostName = vars.hostName;
  networking.networkmanager.enable = true;

  boot.loader.systemd-boot.enable = true;
  boot.loader.systemd-boot.configurationLimit = 10;
  boot.loader.efi.canTouchEfiVariables = true;
  # Windows と並べたとき：起動メニュー（systemd-boot）は Windows の ESP に入り、Windows を自動で一覧に出す。
  # カーネルなどの大きいものは /boot（XBOOTLDR）へ。時計は Windows に合わせて「その土地の時刻」で持つ（行き来で 9 時間ずれない）
  boot.loader.efi.efiSysMountPoint = lib.mkIf dualBoot "/efi";
  boot.loader.systemd-boot.xbootldrMountPoint = lib.mkIf dualBoot "/boot";
  time.hardwareClockInLocalTime = lib.mkIf dualBoot true;

  time.timeZone = "Asia/Tokyo";

  users.users.${vars.userName} = {
    isNormalUser = true;
    description = vars.userName;
    extraGroups = [ "wheel" "networkmanager" "video" "audio" ];
    shell = pkgs.zsh;
    # 最初のログイン後に必ず `passwd` で変更すること
    initialPassword = "theta";
  };
  programs.zsh.enable = true;

  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    auto-optimise-store = true;
    trusted-users = [ "root" "@wheel" ];
  };
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };

  nixpkgs.config.allowUnfree = true; # VS Code など

  # ソフトの説明書（doc）は入れない。配布キャッシュに無いものがあると、その場でビルドが走って
  # インストールが止まることがあるため（man ページは残る）
  documentation.doc.enable = false;

  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
  };
  security.rtkit.enable = true;

  environment.systemPackages = with pkgs; [
    curl wget unzip p7zip btop fastfetch tree
  ];

  system.stateVersion = "26.05";
}
