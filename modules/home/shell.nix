{ config, pkgs, ... }:
let
  cur = "${config.xdg.stateHome}/theta/current";
  seal = "${pkgs.theta-seal-ans}/share/theta/seal"; # 紋章の文字の絵（pkgs/theta-seal-ans）
in
{
  programs.zsh = {
    enable = true;
    # 文字だけの画面（TTY）は日本語を表示できないので、そこでは表示を英語にする
    envExtra = ''
      if [[ "$TERM" == linux ]]; then
        export LANG=C.UTF-8 LC_MESSAGES=C.UTF-8 LANGUAGE=en
      fi
    '';
    # fastfetch のロゴ：kitty・Ghostty は絵そのもの（config.jsonc）。ほかの端末は紋章の文字の絵、TTY は 16 色の版
    initContent = ''
      fastfetch() {
        case "$TERM" in
          xterm-kitty|xterm-ghostty) command fastfetch "$@" ;;
          linux) command fastfetch --logo-type file-raw --logo ${seal}/tty.ans "$@" ;;
          *) command fastfetch --logo-type file-raw --logo ${seal}/fastfetch.ans "$@" ;;
        esac
      }
    '';
    # SSH でログインしたら、紋章とあいさつを出す
    loginExtra = ''
      if [[ -n "$SSH_CONNECTION" && -t 1 ]]; then
        echo
        command cat ${seal}/motd.ans   # cat は bat の別名なので、本物の cat で
        printf '\n  \e[1;33mTHETA OS\e[0m  %s\n\n' "$(command cat /etc/theta-host 2>/dev/null || hostname)"
      fi
    '';
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;
    shellAliases = {
      ls = "eza --icons=auto";
      ll = "eza -l --icons=auto --git";
      cat = "bat";
      # 手元の変更を反映（nh：進み具合と、何の版が変わったかの一覧が出る）
      rebuild = "nh os switch -H $(cat /etc/theta-host)";
    };
  };

  # プロンプト・fzf の色は theta-theme が今のテーマで書き出したものを読む
  programs.starship = {
    enable = true;
    configPath = "${cur}/starship.toml";
  };
  home.sessionVariables.FZF_DEFAULT_OPTS_FILE = "${cur}/fzf.opts";

  programs.git = {
    enable = true;
    # 名前とメールは各自で: git config --global user.name / user.email
  };

  programs.eza.enable = true;
  programs.bat = {
    enable = true;
    config.theme = "ansi"; # ターミナル（＝テーマ）の 16 色に従う
  };
  programs.fzf.enable = true;
  programs.zoxide.enable = true;
  programs.btop = {
    enable = true;
    settings = {
      color_theme = "theta"; # theta-theme が ~/.config/btop/themes/theta.theme に書く
      theme_background = false; # 地を塗らない（端末の透け具合がそのまま効く）
    };
  };

  # fastfetch：ロゴを Theta の紋章の絵に（kitty・Ghostty は絵。ほかの端末は上の zsh の fastfetch() で紋章の文字の絵）
  xdg.configFile."fastfetch/config.jsonc".text = builtins.toJSON {
    logo = {
      type = "auto";
      source = "${pkgs.theta-plymouth}/share/plymouth/themes/theta/seal.png";
      width = 30;
      padding = { top = 1; right = 4; };
    };
    display.separator = "  ";
    modules = [ "title" "separator" "os" "host" "kernel" "uptime" "packages" "shell" "wm" "terminal"
                "cpu" "gpu" "memory" "disk" "battery" "break" "colors" ];
  };

  # vim：テーマの配色を読む
  home.file.".vimrc".text = ''
    syntax on
    set number
    set cursorline
    set laststatus=2
    set encoding=utf-8
    if filereadable(expand("${cur}/vim.vim"))
      execute "source " . fnameescape(expand("${cur}/vim.vim"))
    endif
  '';
}
