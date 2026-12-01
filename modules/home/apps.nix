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

  # 動画（mpv）・画像（imv）・予備の端末（foot）も、今のテーマの色を読む
  xdg.configFile."mpv/mpv.conf".text = ''
    include="${cur}/mpv.conf"
  '';
  xdg.configFile."imv/config".source = config.lib.file.mkOutOfStoreSymlink "${cur}/imv.conf";
  xdg.configFile."foot/foot.ini".text = ''
    include=${cur}/foot.ini
  '';

  # 日本語入力（fcitx5）の候補ウィンドウ：theta-theme が ~/.local/share/fcitx5/themes/theta に書く
  xdg.configFile."fcitx5/conf/classicui.conf".text = ''
    Theme=theta
    DarkTheme=theta
    UseDarkTheme=False
    Font="Noto Sans CJK JP 13"
    MenuFont="Noto Sans CJK JP 12"
    TrayFont="Noto Sans CJK JP 10"
    Vertical Candidate List=False
  '';

  # Qt のアプリも GTK（＝テーマ）の色に合わせる
  qt = {
    enable = true;
    platformTheme.name = "gtk3";
  };

  home.packages = with pkgs; [ mako libnotify foot ];
}
