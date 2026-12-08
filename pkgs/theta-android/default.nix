{ writeShellApplication, makeDesktopItem, symlinkJoin, waydroid, libnotify, systemd, gnused, gnugrep, coreutils, curl, jq, gawk, wl-clipboard, xdg-utils, git, findutils }:
let
  script = writeShellApplication {
    name = "theta-android";
    runtimeInputs = [ waydroid libnotify systemd gnused gnugrep coreutils curl jq gawk wl-clipboard xdg-utils git findutils ];
    text = builtins.readFile ./theta-android.sh;
  };
  # APK をダブルクリックで入れられるように
  desktop = makeDesktopItem {
    name = "theta-android-install";
    desktopName = "Android アプリを入れる";
    exec = "theta-android apk %f";
    icon = "waydroid";
    mimeTypes = [ "application/vnd.android.package-archive" ];
    noDisplay = true;
  };
in
symlinkJoin {
  name = "theta-android";
  paths = [ script desktop ];
  meta.mainProgram = "theta-android";
}
