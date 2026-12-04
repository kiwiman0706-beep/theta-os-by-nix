# 起動の画面を SECURED に合わせる
#   ・起動中：Plymouth のテーマ "theta"（デスクトップの金の紋章。目盛りが進み具合で灯る）
#   ・Esc：文字の起動ログに切り替え（紺の地に金の文字。もう一度 Esc で紋章へ）
#   ・文字の画面（TTY・起動ログ）の 16 色を SECURED の色に
{ lib, pkgs, ... }:
{
  boot.plymouth = {
    enable = true;
    theme = "theta";
    themePackages = [ pkgs.theta-plymouth ];
    font = "${pkgs.theta-fonts}/share/fonts/truetype/share_tech_mono.ttf";
  };

  # 起動中の細かい文字を紋章の上に出さない（ログは Esc で見られる）
  boot.consoleLogLevel = lib.mkDefault 3;
  boot.initrd.verbose = false;
  boot.kernelParams = [
    "quiet"
    "udev.log_level=3"
    "rd.udev.log_level=3"
    "systemd.show_status=true"   # Esc で見るログに [ OK ] の行を出す
    # 文字の画面の 16 色（0 = 紺の地、7 = ふだんの文字 = 金、2 = OK の緑、1 = 失敗の赤）
    "vt.default_red=7,224,127,217,79,181,92,217,42,240,157,246,124,205,134,246"
      "vt.default_grn=19,106,191,180,168,139,198,180,59,138,216,227,194,168,221,227"
      "vt.default_blu=48,79,142,90,232,224,208,90,102,112,170,161,242,240,228,161"
  ];
}
