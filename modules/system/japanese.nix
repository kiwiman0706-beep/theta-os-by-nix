{ config, pkgs, ... }:
{
  i18n.defaultLocale = "ja_JP.UTF-8";
  i18n.extraLocaleSettings.LC_MESSAGES = "ja_JP.UTF-8";

  # 日本語入力 (Mozc)。切替は 半角/全角 キー、または Ctrl+Space
  i18n.inputMethod = {
    enable = true;
    type = "fcitx5";
    fcitx5 = {
      waylandFrontend = true;
      addons = with pkgs; [ fcitx5-mozc fcitx5-gtk ];
      # 最初から「日本語キーボード ＋ Mozc」。半角／全角（または Ctrl+Space）で切り替え
      settings.inputMethod = {
        GroupOrder."0" = "Default";
        "Groups/0" = {
          Name = "Default";
          "Default Layout" = config.theta.keyboard;
          DefaultIM = "mozc";
        };
        "Groups/0/Items/0".Name = "keyboard-${config.theta.keyboard}";
        "Groups/0/Items/1".Name = "mozc";
      };
    };
  };

  # TTY のキー配列（theta.keyboard。JIS か US）
  console.keyMap = if config.theta.keyboard == "jp" then "jp106" else "us";

  fonts = {
    packages = with pkgs; [
      noto-fonts
      noto-fonts-cjk-sans
      noto-fonts-cjk-serif
      noto-fonts-color-emoji
      nerd-fonts.jetbrains-mono
    ];
    fontconfig.defaultFonts = {
      sansSerif = [ "Noto Sans CJK JP" ];
      serif = [ "Noto Serif CJK JP" ];
      monospace = [ "JetBrainsMono Nerd Font" ];
      emoji = [ "Noto Color Emoji" ];
    };
  };
}
