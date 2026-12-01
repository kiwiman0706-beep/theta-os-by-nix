{ config, pkgs, ... }:
let
  cur = "${config.xdg.stateHome}/theta/current";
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
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;
    shellAliases = {
      ls = "eza --icons=auto";
      ll = "eza -l --icons=auto --git";
      cat = "bat";
      # 手元の変更を反映
      rebuild = "sudo nixos-rebuild switch --flake ~/theta-os-by-nix#$(cat /etc/theta-host)";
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
    settings.color_theme = "theta"; # theta-theme が ~/.config/btop/themes/theta.theme に書く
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
