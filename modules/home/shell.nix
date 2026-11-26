{ pkgs, ... }:
{
  programs.zsh = {
    enable = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;
    shellAliases = {
      ls = "eza --icons";
      ll = "eza -l --icons --git";
      cat = "bat";
      # 手元の変更を反映
      rebuild = "sudo nixos-rebuild switch --flake ~/theta-os-by-nix#$(cat /etc/theta-host)";
    };
  };

  programs.starship = {
    enable = true;
    settings = {
      add_newline = false;
      character = { success_symbol = "[θ](bold cyan)"; error_symbol = "[θ](bold red)"; };
    };
  };

  programs.git = {
    enable = true;
    # 名前とメールは各自で: git config --global user.name / user.email
  };

  programs.eza.enable = true;
  programs.bat.enable = true;
  programs.fzf.enable = true;
  programs.zoxide.enable = true;
  programs.btop.enable = true;
}
