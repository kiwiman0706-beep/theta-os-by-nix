{ vars, ... }:
{
  imports = [
    ./hyprland.nix
    ./theme.nix
    ./apps.nix
    ./shell.nix
    ./everyday.nix
    ./niri.nix
  ];

  home.username = vars.userName;
  home.homeDirectory = "/home/${vars.userName}";
  home.stateVersion = "26.05";
  programs.home-manager.enable = true;
}
