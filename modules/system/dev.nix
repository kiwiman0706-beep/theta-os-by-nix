{ config, lib, pkgs, ... }:
{
  environment.systemPackages = with pkgs; [ git vim ] ++ lib.optionals config.theta.apps (with pkgs; [
    gh
    vscode
    python312
    python312Packages.pip
    nodejs_24
    gcc gnumake
  ]);
  programs.nix-ld.enable = true; # pip / npm のバイナリ配布物を動かすため
}
