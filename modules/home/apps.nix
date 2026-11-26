{ pkgs, ... }:
{
  programs.kitty = {
    enable = true;
    settings = {
      window_padding_width = 12;
      confirm_os_window_close = 0;
      cursor_shape = "beam";
    };
  };

  programs.rofi = {
    enable = true;
    extraConfig = {
      show-icons = true;
      display-drun = "  アプリ";
      drun-display-format = "{name}";
    };
  };

  services.mako = {
    enable = true;
    settings = {
      border-radius = 12;
      default-timeout = 5000;
      padding = "12";
    };
  };

  gtk.enable = true;
  qt.enable = true;

  programs.firefox = {
    enable = true;
    profiles.default.isDefault = true;
  };
  stylix.targets.firefox.profileNames = [ "default" ];

  home.packages = with pkgs; [ papirus-icon-theme ];
}
