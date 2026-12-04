# 起動の画面を SECURED に合わせる
#   ・起動中：Plymouth のテーマ "theta"（デスクトップの金の紋章。目盛りが進み具合で灯る）
#   ・Esc：文字の起動ログに切り替え（紺の地に金の文字。もう一度 Esc で紋章へ）
#   ・文字の画面（TTY・起動ログ）の 16 色を SECURED の色に
#   ・起動の画面 → ログイン画面 → デスクトップの間に、文字の画面を挟まない（下の「つなぎ目」）
{ config, lib, pkgs, ... }:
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
    # [ OK ] の行は出さない（失敗・遅れだけ）。true にすると、紋章が出る前（画面ドライバーの読み込み待ち）に文字の行が流れる
    "systemd.show_status=auto"
    "rd.systemd.show_status=auto"
    "vt.global_cursor_default=0" # 文字の画面のカーソルを出さない（つなぎ目で点滅しない）
    # 文字の画面の 16 色（0 = 紺の地、7 = ふだんの文字 = 金、2 = OK の緑、1 = 失敗の赤）
    "vt.default_red=7,224,127,217,79,181,92,217,42,240,157,246,124,205,134,246"
      "vt.default_grn=19,106,191,180,168,139,198,180,59,138,216,227,194,168,221,227"
      "vt.default_blu=48,79,142,90,232,224,208,90,102,112,170,161,242,240,228,161"
  ];

  # ── つなぎ目：起動の画面 → ログイン画面
  # ふつうは Plymouth が先に終わって文字の画面が見え、それからログイン画面が出る。
  # ログイン画面（greetd）を起こす直前に「最後の絵を残したまま」Plymouth を終わらせ、
  # 紋章の絵が出たまま、同じ場面のログイン画面に切り替わるようにする。
  # Plymouth を（絵を消して）終わらせる plymouth-quit は起動の流れから外し、ログイン画面が起動できなかったときだけ使う。
  # ※ greetd に「plymouth-quit と両立しない（Conflicts）」を書くと、rebuild で plymouth-quit が起こされた時に
  #   greetd ごとデスクトップが止まる（実際に起きた）ので書かない
  services.greetd.greeterManagesPlymouth = true;
  systemd.services.plymouth-quit.wantedBy = lib.mkForce [ ];
  systemd.services.greetd = {
    after = [ "plymouth-start.service" ];
    onFailure = [ "plymouth-quit.service" ];
    # 既定の idle だと「ほかの起動が片づくまで」最大 5 秒待つ（Plymouth の終わりを待つ役もいるので必ず待つ）
    serviceConfig.Type = lib.mkForce "simple";
    serviceConfig.ExecStartPre = [ "-${config.boot.plymouth.package}/bin/plymouth quit --retain-splash" ];
  };
}
