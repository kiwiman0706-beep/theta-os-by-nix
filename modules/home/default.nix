{ vars, ... }:
{
  imports = [
    ./hyprland.nix
    ./waybar.nix
    ./apps.nix
    ./shell.nix
  ];

  home.username = vars.userName;
  home.homeDirectory = "/home/${vars.userName}";
  home.stateVersion = "26.05";
  programs.home-manager.enable = true;
}
