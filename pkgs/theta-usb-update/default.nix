# Ventoy の USB を最新にする道具（LiveUSB の ISO を作り直す・netinstall を新しくする・追加パック）。メニューから押せる
{ writeShellApplication, makeDesktopItem, symlinkJoin, coreutils, util-linux, gawk, findutils, curl, git, udisks, diffutils, gnugrep, gnused }:
let
  app = writeShellApplication {
    name = "theta-usb-update";
    runtimeInputs = [ coreutils util-linux gawk findutils curl git udisks diffutils gnugrep gnused ];
    text = builtins.readFile ./theta-usb-update.sh;
  };
  desktop = makeDesktopItem {
    name = "theta-usb-update";
    desktopName = "Theta OS の USB を最新にする";
    comment = "Ventoy の USB の LiveUSB・インストーラー・追加パックを新しくする";
    exec = "sh -c \"kitty --class theta-usb-update -e theta-usb-update || foot --app-id theta-usb-update theta-usb-update\"";
    icon = "drive-removable-media-usb";
    categories = [ "System" ];
  };
in
symlinkJoin { name = "theta-usb-update"; paths = [ app desktop ]; meta.mainProgram = "theta-usb-update"; }
