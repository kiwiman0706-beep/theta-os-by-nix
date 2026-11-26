{ pkgs, ... }:
let
  # Nord 色の壁紙をビルド時に生成 (外部ダウンロード不要)
  wallpaper = pkgs.runCommand "theta-wallpaper.png"
    { nativeBuildInputs = [ pkgs.imagemagick ]; } ''
    magick -size 3840x2160 gradient:'#2E3440-#3B4252' \
      \( -size 3840x2160 radial-gradient:'#5E81AC-#2E3440' -alpha set -channel A -evaluate set 55% \) \
      -gravity center -compose over -composite \
      \( -size 3840x2160 xc:none -fill '#88C0D033' -draw 'circle 2900,600 2900,1500' \
         -fill '#B48EAD22' -draw 'circle 800,1700 800,2500' -blur 0x120 \) \
      -compose screen -composite $out
  '';
in
{
  stylix = {
    enable = true;
    polarity = "dark";
    base16Scheme = "${pkgs.base16-schemes}/share/themes/nord.yaml";
    image = wallpaper;

    cursor = {
      package = pkgs.bibata-cursors;
      name = "Bibata-Modern-Ice";
      size = 24;
    };

    fonts = {
      monospace = { package = pkgs.nerd-fonts.jetbrains-mono; name = "JetBrainsMono Nerd Font"; };
      sansSerif = { package = pkgs.noto-fonts-cjk-sans; name = "Noto Sans CJK JP"; };
      serif = { package = pkgs.noto-fonts-cjk-serif; name = "Noto Serif CJK JP"; };
      emoji = { package = pkgs.noto-fonts-color-emoji; name = "Noto Color Emoji"; };
      sizes = { terminal = 12; applications = 11; desktop = 11; popups = 11; };
    };

    opacity = { terminal = 0.88; popups = 0.92; };
  };
}
