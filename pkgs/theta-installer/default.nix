# LiveUSB のインストーラー：「Theta OS をインストール」の画面（shell/installer.qml）を開く。
# 実際に入れるのは scripts/install.sh（選んだ値を環境変数で、パスワードは標準入力で渡す）
{ lib, writeShellApplication, makeDesktopItem, symlinkJoin, quickshell, procps, systemd, util-linux, coreutils, gnutar, zstd, gnused, theta-theme, theta-plymouth, userName ? "kiwi" }:
let
  # USB（Ventoy など）の追加パック・Wi-Fi の一覧を読む手伝い（root で動かす。installer.qml が sudo -n で呼ぶ）
  media = writeShellApplication {
    name = "theta-install-media";
    runtimeInputs = [ util-linux coreutils gnutar zstd gnused ];
    text = builtins.readFile ./media.sh;
  };
  app = writeShellApplication {
    name = "theta-install";
    runtimeInputs = [ quickshell procps systemd ];
    text = ''
      # もう開いていれば、もう 1 つは開かない
      if pgrep -f "shell/installer.qml" >/dev/null; then exit 0; fi
      # VM の中（3D の描画が弱い）は、ソフトウェアで描く
      if systemd-detect-virt -q; then export QT_QUICK_BACKEND=software LIBGL_ALWAYS_SOFTWARE=1; fi
      export THETA_INSTALL_SCRIPT=${../../scripts/install.sh}
      export THETA_INSTALL_MEDIA=${lib.getExe media}
      export THETA_INSTALL_USER=${lib.escapeShellArg userName}
      export THETA_INSTALL_SEAL=${theta-plymouth}/share/plymouth/themes/theta/seal.png
      exec qs -p ${theta-theme}/share/theta/shell/installer.qml "$@"
    '';
  };
  desktop = makeDesktopItem {
    name = "theta-install";
    desktopName = "Theta OS をインストール";
    comment = "この PC に Theta OS を入れる";
    exec = "theta-install";
    icon = "system-software-install";
    categories = [ "System" ];
  };
in
symlinkJoin {
  name = "theta-installer";
  paths = [ app desktop media ];
  meta.mainProgram = "theta-install";
}
