{ writeShellApplication, makeDesktopItem, symlinkJoin, git, curl, coreutils, gnused, gnugrep, appimage-run, libnotify }:
let
  script = writeShellApplication {
    name = "artcraft";
    runtimeInputs = [ git curl coreutils gnused gnugrep appimage-run libnotify ];
    text = builtins.readFile ./artcraft.sh;
  };
  desktop = makeDesktopItem {
    name = "artcraft";
    desktopName = "ArtCraft";
    genericName = "Craft アプリ（PhotoCraft・WordCraft ほか）";
    comment = "PhotoCraft・WordCraft・DeckCraft・GridCraft などを入れて、最新に保つ";
    exec = "artcraft";
    icon = "applications-graphics";
    categories = [ "Graphics" "Office" ];
  };
in
symlinkJoin {
  name = "artcraft";
  paths = [ script desktop ];
  meta.mainProgram = "artcraft";
}
