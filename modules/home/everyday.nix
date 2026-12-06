# ふだん使いの小物：夜の色・画面の色拾い・文字の読み取り（OCR）・録画・端末（Ghostty）・履歴（atuin）・direnv
{ config, lib, pkgs, osConfig, ... }:
let
  isVM = osConfig.theta.isVM or false;
  cur = "${config.xdg.stateHome}/theta/current";

  # 範囲を選ぶ → 文字にしてクリップボードへ（日本語・横書き＋英語。縦書きは theta-ocr vert）
  ocr = pkgs.writeShellApplication {
    name = "theta-ocr";
    runtimeInputs = with pkgs; [ grim slurp wl-clipboard libnotify
      (tesseract.override { enableLanguages = [ "eng" "jpn" "jpn_vert" ]; }) ];
    text = ''
      lang="jpn+eng"; [ "''${1:-}" = vert ] && lang="jpn_vert+eng"
      area=$(slurp) || exit 0
      text=$(grim -g "$area" -t png - | tesseract - - -l "$lang" --psm 6 2>/dev/null \
        | sed -E 's/([^ -~]) ([^ -~])/\1\2/g; s/([^ -~]) ([^ -~])/\1\2/g') # 日本語の字の間に入る空白を詰める
      if [ -z "''${text//[[:space:]]/}" ]; then
        notify-send -a Theta "文字を読み取れませんでした" "もう少し大きく選ぶと読めることがあります"; exit 1
      fi
      printf '%s' "$text" | wl-copy
      notify-send -a Theta "文字をコピーしました" "$(printf '%s' "$text" | head -c 200)"
    '';
  };

  # 画面の録画：1 回目で始め（範囲を選ぶ。Esc で画面全体）、2 回目で止める。~/Videos/Screencasts に保存
  record = pkgs.writeShellApplication {
    name = "theta-record";
    runtimeInputs = with pkgs; [ wf-recorder slurp libnotify procps coreutils ];
    text = ''
      if pgrep -x wf-recorder >/dev/null; then
        pkill -INT -x wf-recorder
        notify-send -a Theta "録画を止めました" "ホームの Videos/Screencasts に保存しました"
        exit 0
      fi
      dir="$HOME/Videos/Screencasts"; mkdir -p "$dir"
      file="$dir/$(date +%Y%m%d-%H%M%S).mp4"
      args=()
      if area=$(slurp 2>/dev/null); then args=(-g "$area"); fi
      [ "''${1:-}" = audio ] && args+=(--audio)
      notify-send -a Theta "録画しています" "止めるときはもう一度 Super+Shift+R か、上のバーの REC"
      # 上のバーが「● REC 経った時間」を出すための印（始めた時刻）
      mark="''${XDG_RUNTIME_DIR:-/tmp}/theta-record"
      date +%s > "$mark"
      trap 'rm -f "$mark"' EXIT
      wf-recorder "''${args[@]}" -f "$file"
    '';
  };
in
{
  home.packages = [ ocr record pkgs.hyprpicker pkgs.cava ] ++ lib.optionals (!isVM) [ pkgs.ghostty ];

  # ── 夜の色：19 時から画面を暖かい色に、6 時に戻す
  services.hyprsunset = {
    enable = true;
    settings.profile = [
      { time = "6:00"; identity = true; }
      { time = "19:00"; temperature = 4500; }
    ];
  };

  # ── Ghostty：速くて Wayland に合う端末。色は今のテーマ（theta-theme が書く ghostty.conf）。VM では 3D が要るので入れない
  xdg.configFile."ghostty/config" = lib.mkIf (!isVM) {
    text = ''
      config-file = ?${cur}/ghostty.conf
      window-decoration = false
      confirm-close-surface = false
      cursor-style = bar
      shell-integration-features = no-cursor
    '';
  };

  # ── コマンドの履歴を検索（Ctrl+R）。履歴はこの PC の中だけ（同期しない）
  programs.atuin = {
    enable = true;
    enableZshIntegration = true;
    flags = [ "--disable-up-arrow" ];
    settings = {
      auto_sync = false;
      update_check = false;
      style = "compact";
      inline_height = 20;
    };
  };

  # ── フォルダに入るだけで、そのフォルダの開発環境（flake・.envrc）に切り替わる
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
    silent = true;
  };
}
