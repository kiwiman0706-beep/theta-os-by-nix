{ pkgs, lib, config, vars, ... }:
let
  # 予備の文字のログイン画面（グラフィカルなログイン画面が起動できなかったとき）
  tuigreet = builtins.concatStringsSep " " [
        "${pkgs.tuigreet}/bin/tuigreet"
        "--time --remember --remember-session --asterisks"
        "--sessions ${config.services.displayManager.sessionData.desktops}/share/wayland-sessions"
        "--greeting 'Theta OS'"
        # 16 色で、金（yellow）と紺（blue）寄りに
        "--theme 'border=yellow;title=yellow;greet=white;time=yellow;prompt=yellow;input=white;action=blue;button=yellow;container=black'"
      ];
in
{
  programs.hyprland.enable = true;

  # ログイン画面：Quickshell で今のテーマのまま描く（theta-greeter）。起動できなければ tuigreet に戻る
  services.greetd = {
    enable = true;
    settings.default_session = {
      user = "greeter";
      command = "env THETA_SESSIONS_DIR=${config.services.displayManager.sessionData.desktops}/share/wayland-sessions"
        + " XKB_DEFAULT_LAYOUT=${config.theta.keyboard}"
        + lib.optionalString config.theta.isVM " THETA_GREETER_SOFTWARE=1"
        + lib.optionalString (config.theta.panel != null) (let p = config.theta.panel; in
            " THETA_OUTPUTS=${lib.concatStringsSep "," p.outputs} THETA_TRANSFORM=${toString (p.transform * 90)} THETA_SCALE=${toString p.scale}")
        + " ${pkgs.theta-greeter}/bin/theta-greeter ${tuigreet}";
    };
  };
  # theta-theme がログイン画面用のテーマと壁紙を置く場所（ログイン画面はホームを読めない）
  systemd.tmpfiles.rules = [
    "d /var/lib/theta 0755 root root -"
    "d /var/lib/theta/greeter 0755 ${vars.userName} users -"
  ];

  environment.sessionVariables.NIXOS_OZONE_WL = "1"; # VS Code などを Wayland で

  security.pam.services.hyprlock = { };
  services.gvfs.enable = true;
  services.udisks2.enable = true;
  hardware.graphics.enable = true;

  # ── ファイル：ふだんは Nautilus（縮小表示つき）。Space で中身をのぞく（Sushi。Mac の QuickLook にあたる）
  services.gnome.sushi.enable = true;
  # 縮小表示を作る道具（動画・電子書籍・新しい画像の形式・Office・テキスト・フォント）。PDF は Papers が持っている
  # Space のプレビュー（Sushi）は、画像・PDF・動画・音・テキスト・HTML のほか、Office も（LibreOffice で PDF にして）見せる
  environment.pathsToLink = [ "/share/thumbnailers" ];
  programs.gdk-pixbuf.modulePackages = with pkgs; [ webp-pixbuf-loader libavif libheif.lib libjxl ];

  # ── もう 1 つのファイラー：Thunar（軽い GTK3。ツリー表示・タブ・一括の名前変更。テーマの透け具合がよく効く）
  #    ふだんは Nautilus のまま。START の「Thunar ファイルマネージャー」か `thunar` で開く
  programs.thunar = {
    enable = true;
    plugins = with pkgs; [
      thunar-archive-plugin   # 右クリックで圧縮・展開
      thunar-volman           # USB メモリなどをつないだとき
      thunar-media-tags-plugin # 音楽ファイルの情報・一括の名前変更
    ];
  };
  programs.xfconf.enable = true; # Thunar の設定（表示の形・ツリー表示など）を覚える
  services.tumbler.enable = true; # Thunar の縮小表示（動画・PDF・画像）

  environment.systemPackages = with pkgs; [
    nautilus
    gnome-text-editor       # テキストの編集（ふだん .txt などを開くのはこれ）
    ffmpegthumbnailer       # 動画の縮小表示
    gnome-epub-thumbnailer  # EPUB・MOBI の表紙
    libheif                 # HEIC（iPhone の写真）の縮小表示
    theta-thumbnailers      # Office・テキスト・音楽のジャケット・RAW・PSD・3D・FB2 の縮小表示（pkgs/theta-thumbnailers）
    gnome-font-viewer       # フォントを見る・入れる（フォントの縮小表示も）
    libjxl                  # JPEG XL の縮小表示
    gthumb                  # 写真の一覧と、カメラの RAW を見る（明るさ・切り抜きなどの軽い直しも）
    file-roller             # 圧縮ファイルの中を見る・取り出す・作る（zip・7z・rar・tar…）
    grim slurp wl-clipboard cliphist
    brightnessctl playerctl
    pwvucontrol         # 音の出入り（PipeWire 用に作られた GTK4 の新しい音量設定）
    networkmanagerapplet
  ];
}
