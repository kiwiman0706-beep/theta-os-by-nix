{ config, lib, pkgs, osConfig, ... }:
let
  isVM = osConfig.theta.isVM or false;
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

  # Thunar の見た目：左はフォルダの木（ツリー表示）、メニューバーは隠して ⋮ のボタンに、縮小表示はいつも
  #   （rebuild のたびにこの形に戻る。変えたいときはここを直す）
  xfconf.settings.thunar = {
    "last-side-pane" = "ThunarTreePane";
    "last-menubar-visible" = false;
    "misc-thumbnail-mode" = "THUNAR_THUMBNAIL_MODE_ALWAYS";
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

  home.packages = with pkgs; [ mako libnotify foot ripgrep ];

  # ── ファイラー Yazi（ふだん使い）。Super+E、フォルダを開くとき、検索のフォルダもこれ
  #   キー：Enter 開く ／ ←→ 上下の階層 ／ Space 選ぶ ／ y コピー・x 切り取り・p 貼り付け ／ d ゴミ箱
  #         a 新規（名前の最後に / でフォルダ）／ r 名前の変更 ／ / 絞り込み ／ z 最近のフォルダへ（zoxide）
  #         . 隠しファイル ／ t 新しいタブ ／ O 開くアプリを選ぶ ／ ~ ヘルプ ／ q 終わる
  #   端末で y と打つと Yazi が開き、終えたときのフォルダに移る
  programs.yazi = {
    enable = true;
    enableZshIntegration = true;
    shellWrapperName = "y";
    settings = {
      mgr = {
        ratio = [ 1 3 4 ];
        sort_by = "natural";       # file2 が file10 より前に来る
        sort_dir_first = true;
        linemode = "size";
        show_hidden = false;
        show_symlink = true;
      };
      preview = {
        max_width = 1200;
        max_height = 1400;
      };
      opener = {
        edit = [
          { run = "\${EDITOR:-vim} %s"; block = true; desc = "Vim"; for = "unix"; }
          { run = "code %s"; orphan = true; desc = "VS Code"; for = "unix"; }
        ];
      };
    };
  };
  # 配色は今のテーマ（theta-theme が書き出す）
  xdg.configFile."yazi/theme.toml".source = config.lib.file.mkOutOfStoreSymlink "${cur}/yazi.toml";

  # フォルダを開く（ほかのアプリ・検索から）ときの入口
  xdg.desktopEntries.theta-files = {
    name = "Files";
    genericName = "File Manager (Yazi)";
    exec = "${lib.optionalString isVM "env LIBGL_ALWAYS_SOFTWARE=1 "}kitty --class theta-files -e yazi %f";
    icon = "system-file-manager";
    terminal = false;
    categories = [ "System" "FileTools" "FileManager" ];
    mimeType = [ "inode/directory" ];
  };

  # メール（aerc を端末で）。ドックの初めのピン留めにも入れてある（shell/AgencyDock.qml）。
  # 設定（~/.config/aerc/accounts.conf）が無ければ、aerc が最初に案内を出す。Gmail は README の「メールとカレンダー（TUI）」
  xdg.desktopEntries.theta-mail = {
    name = "Mail";
    genericName = "Mail (aerc)";
    exec = "${lib.optionalString isVM "env LIBGL_ALWAYS_SOFTWARE=1 "}kitty --class theta-mail -e aerc";
    icon = "mail-client";
    terminal = false;
    categories = [ "Network" "Email" ];
    settings.StartupWMClass = "theta-mail";
  };

  # Nautilus：アイコンは小さめ（小さな画面でも一度に多く見える。絵は theta-theme icons で描いた角ばった形）
  dconf.settings."org/gnome/nautilus/icon-view".default-zoom-level = "small";
}
