{ config, pkgs, ... }:
let
  cur = "${config.xdg.stateHome}/theta/current";
in
{
  programs.kitty = {
    enable = true;
    settings = {
      window_padding_width = 12;
      confirm_os_window_close = 0;
      cursor_shape = "beam";
    };
    extraConfig = "include ${cur}/kitty.conf";
  };

  programs.rofi = {
    enable = true;
    theme = "${cur}/rofi.rasi";
    extraConfig = {
      show-icons = true;
      drun-display-format = "{name}";
    };
  };

  programs.firefox = {
    enable = true;
    profiles.default.isDefault = true;
  };

  home.packages = with pkgs; [ mako libnotify ];
}
