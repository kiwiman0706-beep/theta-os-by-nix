{ pkgs, ... }:
{
  environment.systemPackages = with pkgs; [
    git gh
    vim
    vscode
    python312
    python312Packages.pip
    nodejs_24
    gcc gnumake
  ];
  programs.nix-ld.enable = true; # pip / npm のバイナリ配布物を動かすため
}
