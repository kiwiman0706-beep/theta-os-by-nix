# netinstall の USB：NixOS 公式の最小 ISO に、Theta OS を入れる道具（theta-netinstall）を足したもの
#   作る：nix build .#netinstall-iso（GitHub の Releases「netinstall」にも置く）
#   起動すると、文字の画面で Wi-Fi → 機種 → ディスク → パスワード を聞いて入れる。設定とアプリはネットから
{ lib, pkgs, ... }:
let
  netinstall = pkgs.writeShellApplication {
    name = "theta-netinstall";
    runtimeInputs = with pkgs; [ networkmanager git curl util-linux coreutils gnused gawk gnugrep findutils kbd systemd gnutar zstd exfatprogs ];
    bashOptions = [ "nounset" ];   # 聞きながら進むので、途中のエラーで止めずに自分で扱う
    text = builtins.replaceStrings [ "@seal@" ] [ "${./seal.ans}" ] (builtins.readFile ./theta-netinstall.sh);
  };
in
{
  image.baseName = lib.mkForce "theta-netinstall-x86_64";
  isoImage = {
    volumeID = "THETA_NETINSTALL";
    appendToMenuLabel = " Theta OS netinstall";
  };

  environment.systemPackages = [ netinstall pkgs.git ];

  # 文字を少し大きく（GPD Pocket 2 の 7 インチでも読めるように）
  console = {
    packages = [ pkgs.terminus_font ];
    font = "ter-v24n";
    earlySetup = true;
  };

  # tty1 に自動でログインしたら、すぐ始める（1 回だけ。やめたら sudo theta-netinstall でまた）
  environment.loginShellInit = ''
    if [ "$(tty)" = /dev/tty1 ] && [ ! -e /tmp/.theta-netinstall-started ]; then
      touch /tmp/.theta-netinstall-started
      sudo theta-netinstall
    fi
  '';
  services.getty.helpLine = lib.mkForce ''

    Theta OS netinstall: run "sudo theta-netinstall" to install.
  '';

  nix.settings.experimental-features = [ "nix-command" "flakes" ];
}
