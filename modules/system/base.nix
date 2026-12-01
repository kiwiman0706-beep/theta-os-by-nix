{ pkgs, vars, ... }:
{
  networking.hostName = vars.hostName;
  networking.networkmanager.enable = true;

  boot.loader.systemd-boot.enable = true;
  boot.loader.systemd-boot.configurationLimit = 10;
  boot.loader.efi.canTouchEfiVariables = true;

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
    curl wget unzip p7zip htop btop fastfetch tree
  ];

  system.stateVersion = "26.05";
}
