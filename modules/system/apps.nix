# 入れておくアプリ（厳選）
{ config, pkgs, lib, vars, ... }:
let
  x86 = pkgs.stdenv.hostPlatform.isx86_64;
  # Chrome は x86_64 だけ。ARM（UTM）では Chromium
  browser = if x86 then pkgs.google-chrome else pkgs.chromium;
  browserDesktop = if x86 then "google-chrome.desktop" else "chromium-browser.desktop";
in
{
  environment.systemPackages = lib.optionals config.theta.apps ([
    browser
    pkgs.waydroid-helper   # Waydroid の設定と拡張（ARM 用アプリのための libndk／libhoudini、GApps など）
    pkgs.theta-android     # theta-android setup / apk / show
    pkgs.theta-voice       # 声でアプリを起動（Super+M・START の長押し。聞き取りはオフラインの Vosk）
    pkgs.theta-usb-update  # Ventoy の USB を最新にする（メニュー「Theta OS の USB を最新にする」）
    pkgs.theta-extra       # 追加パック（Office など、USB に持ち歩くソフト）を作る・入れる。theta-extra list
    pkgs.artcraft          # ArtCraft Launcher（PhotoCraft・WordCraft・DeckCraft・GridCraft…）を最新で
    pkgs.claude-code       # claude
    pkgs.gemini-cli        # gemini
    pkgs.codex             # codex（ChatGPT の OpenAI）
  ] ++ lib.optionals x86 [
    pkgs.theta-music-hatch # Theta Music Hatch（NAS の音楽。Hatch シリーズの Linux 版。x86_64 のみ）
    pkgs.synology-drive-client # Synology Drive Client（NAS のフォルダを同期。公式の Linux 版。x86_64 のみ）
  ]);

  # ── ArtCraft：クリエイティブ系 7 本（PhotoCraft・VectorCraft・DesignCraft・LightCraft・FilmCraft・EffectCraft・PdfCraft）は
  # artcraft-nix のパッケージで（x86_64 のみ）。Office 系（WordCraft など）は ArtCraft Launcher（artcraft）から
  programs.artcraft.enable = x86;

  # ── AppImage をそのまま動かす（ArtCraft Launcher から入れたアプリは AppImage で入る）
  programs.appimage = {
    enable = true;
    binfmt = true;
  };

  # ── Chrome：既定のブラウザにし、theta-theme が作るテーマ（拡張機能）を読ませる
  # Chrome は /usr/share/google-chrome/extensions の JSON を見て、外部の拡張機能を入れる
  systemd.tmpfiles.rules = lib.optional (!x86) "d /usr/share 0755 root root -" ++ [
    "d /usr/share/google-chrome 0755 root root -"
    "d /usr/share/chromium 0755 root root -"
    "L+ /usr/share/google-chrome/extensions - - - - /home/${vars.userName}/.local/state/theta/chrome-ext"
    "L+ /usr/share/chromium/extensions - - - - /home/${vars.userName}/.local/state/theta/chrome-ext"
  ];
  xdg.mime.defaultApplications = {
    "text/html" = browserDesktop;
    "x-scheme-handler/http" = browserDesktop;
    "x-scheme-handler/https" = browserDesktop;
    "application/vnd.android.package-archive" = "theta-android-install.desktop";
    "inode/directory" = "org.gnome.Nautilus.desktop"; # フォルダは Nautilus で開く（Yazi は Super+Ctrl+E）
    "application/pdf" = "org.gnome.Papers.desktop";
    # テキストは「テキスト エディター」で開く（決めておかないと SpeechNote が開いて「置き換え／追加」を聞いてくる）
  } // lib.genAttrs [ "text/plain" "text/markdown" "text/x-log" "application/x-shellscript" "application/json" "application/xml" "text/csv" ] (_: "org.gnome.TextEditor.desktop") // {
  } // lib.genAttrs (map (x: "image/" + x) [ "png" "jpeg" "gif" "webp" "bmp" "tiff" "svg+xml" "avif" "heic" "jxl" "x-icon" ]) (_: "org.gnome.Loupe.desktop")
  # 動画は mpv（テーマの色）、音は Decibels
  // lib.genAttrs (map (x: "video/" + x) [ "mp4" "x-matroska" "webm" "quicktime" "x-msvideo" "mpeg" "x-ms-wmv" "3gpp" "mp2t" ]) (_: "mpv.desktop")
  // lib.genAttrs (map (x: "audio/" + x) [ "mpeg" "mp4" "x-m4a" "flac" "x-flac" "ogg" "x-vorbis+ogg" "opus" "wav" "x-wav" "aac" "x-aiff" ]) (_: "org.gnome.Decibels.desktop")
  # Office は ONLYOFFICE（x86_64。形がずれにくい）、ARM では LibreOffice
  // lib.genAttrs [ "application/msword" "application/vnd.openxmlformats-officedocument.wordprocessingml.document" "application/rtf" "application/vnd.oasis.opendocument.text" ]
       (_: if x86 then "onlyoffice-desktopeditors.desktop" else "libreoffice-writer.desktop")
  // lib.genAttrs [ "application/vnd.ms-excel" "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet" "application/vnd.oasis.opendocument.spreadsheet" ]
       (_: if x86 then "onlyoffice-desktopeditors.desktop" else "libreoffice-calc.desktop")
  // lib.genAttrs [ "application/vnd.ms-powerpoint" "application/vnd.openxmlformats-officedocument.presentationml.presentation" "application/vnd.oasis.opendocument.presentation" ]
       (_: if x86 then "onlyoffice-desktopeditors.desktop" else "libreoffice-impress.desktop")
  # 圧縮ファイルは File Roller（中を見てから取り出せる）、電子書籍は Foliate、フォントはフォント ビューアー
  // lib.genAttrs [ "application/zip" "application/x-7z-compressed" "application/vnd.rar" "application/x-rar" "application/x-tar" "application/x-compressed-tar" "application/x-xz-compressed-tar" "application/x-bzip2-compressed-tar" "application/zstd" "application/gzip" ]
       (_: "org.gnome.FileRoller.desktop")
  // lib.genAttrs [ "application/epub+zip" "application/x-mobipocket-ebook" "application/x-fictionbook+xml" "application/x-zip-compressed-fb2" ] (_: "com.github.johnfactotum.Foliate.desktop")
  // lib.genAttrs [ "font/ttf" "font/otf" "font/woff" "font/woff2" "font/collection" "application/x-font-ttf" ] (_: "org.gnome.font-viewer.desktop")
  # カメラの RAW は gThumb（見る・軽く直す。本格的な現像は darktable）
  // lib.genAttrs pkgs.theta-thumbnailers.rawTypes (_: "org.gnome.gThumb.desktop")
  # プログラムや設定のファイルもテキスト エディターで
  // lib.genAttrs [ "text/x-python" "text/x-python3" "text/javascript" "application/javascript" "text/css" "application/x-yaml" "application/yaml" "application/toml" "text/x-nix" "text/x-ini" "text/x-csrc" "text/x-c++src" "text/x-rust" "text/x-go" ]
       (_: "org.gnome.TextEditor.desktop");

  # ── AI：Claude・ChatGPT・Gemini（と Theta Hatch の Web 版）
  # どれも Linux 向けの公式デスクトップアプリが無いので、Chrome の「アプリとしてインストール」（PWA）で
  # 独立した窓のアプリにする（アイコンは Chrome がサイトから取ってくる）。ターミナル用には公式の CLI。
  programs.chromium = {
    enable = true;
    extraOpts.WebAppInstallForceList = map (a: {
      url = a.url;
      default_launch_container = "window";
      create_desktop_shortcut = false;
      fallback_app_name = a.name;
    }) [
      { name = "Claude"; url = "https://claude.ai/"; }
      { name = "ChatGPT"; url = "https://chatgpt.com/"; }
      { name = "Gemini"; url = "https://gemini.google.com/app"; }
      # Google のオフィス（ドキュメント・スプレッドシート・スライド）とドライブ。ドライブは公式の Linux 版が無く、
      # GNOME のファイル（gvfs）からも外れたので、ここで窓のアプリに
      { name = "Google Docs"; url = "https://docs.google.com/document/"; }
      { name = "Google Sheets"; url = "https://docs.google.com/spreadsheets/"; }
      { name = "Google Slides"; url = "https://docs.google.com/presentation/"; }
      { name = "Google Drive"; url = "https://drive.google.com/"; }
      # Theta Hatch の Web 版（Linux のデスクトップ版は無いので、Web 版をアプリとして）
      { name = "Theta Meishi Hatch"; url = "https://kiwiman0706-beep.github.io/Theta.Meishi.Hatch/"; }
      { name = "Theta Mensetsu Hatch"; url = "https://kiwiman0706-beep.github.io/Theta.Mensetsu.Hatch/"; }
      { name = "Theta Oekaki Hatch"; url = "https://kiwiman0706-beep.github.io/Theta.Oekaki.Hatch/"; }
    ];
  };

  # ── Android アプリ（Waydroid）
  virtualisation.waydroid.enable = true;
  # 入れたあと最初にネットにつながったとき、Android の本体（Google Play 付き）と、ARM 用のアプリを動かす libhoudini を
  # 落として入れておく（合わせて 1.3GB ほど。済んでいれば何もしない）。あとは theta-android setup → register で Play ストア
  systemd.services.theta-android-init = lib.mkIf (config.theta.apps && config.virtualisation.waydroid.enable) {
    description = "Android（Waydroid）の本体を Google Play 付きで用意する";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${lib.getExe pkgs.theta-android} init";
      Restart = "on-failure";
      RestartSec = 600;
      Nice = 10;
      IOSchedulingClass = "idle";
    };
  };

  # ── ゲーム：Steam と Proton（GE 版も）。x86_64 だけ
  programs.steam = lib.mkIf x86 {
    enable = true;
    extraCompatPackages = [ pkgs.proton-ge-bin ];
  };
  programs.gamemode.enable = x86;
}
