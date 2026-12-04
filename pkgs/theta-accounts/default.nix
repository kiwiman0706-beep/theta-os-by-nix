# GNOME オンラインアカウントの予定・メールをシェル用の JSON にする小道具（theta_accounts.py を参照）
{ lib, stdenv, python3, wrapGAppsNoGuiHook, gobject-introspection
, glib, gnome-online-accounts, gnome-online-accounts-gtk, evolution-data-server, libical }:
let py = python3.withPackages (p: [ p.pygobject3 ]);
in stdenv.mkDerivation {
  pname = "theta-accounts";
  version = "0.1.0";
  src = ./.;
  nativeBuildInputs = [ wrapGAppsNoGuiHook gobject-introspection ];
  buildInputs = [ glib gnome-online-accounts evolution-data-server libical ];
  dontBuild = true;
  installPhase = ''
    install -Dm755 theta_accounts.py $out/bin/theta-accounts
    substituteInPlace $out/bin/theta-accounts \
      --replace-fail '"@goagtk@"' '"${lib.getExe' gnome-online-accounts-gtk "gnome-online-accounts-gtk"}"'
    sed -i '1i #!${py.interpreter}' $out/bin/theta-accounts
  '';
  meta.mainProgram = "theta-accounts";
}
