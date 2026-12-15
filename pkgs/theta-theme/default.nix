{ lib, stdenvNoCC, makeWrapper, python3, quickshell, rofi, awww, mako, libnotify, librsvg, glib, gsettings-desktop-schemas, procps, dejavu_fonts, theta-fonts, theta-plymouth }:
let
  python = python3.withPackages (ps: [ ps.pillow ps.cryptography ]);
in
stdenvNoCC.mkDerivation {
  pname = "theta-theme";
  version = "0.1.0";
  src = lib.fileset.toSource {
    root = ../..;
    fileset = lib.fileset.unions [ ./theta_theme.py ../../themes ../../shell ../../assets/wallpapers ../../assets/maps ];
  };
  nativeBuildInputs = [ makeWrapper ];
  installPhase = ''
    mkdir -p $out/lib/theta $out/share/theta $out/bin
    cp pkgs/theta-theme/theta_theme.py $out/lib/theta/
    cp -r themes $out/share/theta/themes
    cp -r shell $out/share/theta/shell
    mkdir -p $out/share/theta/assets && cp -r assets/wallpapers assets/maps $out/share/theta/assets/
    makeWrapper ${python}/bin/python3 $out/bin/theta-theme \
      --add-flags "-I $out/lib/theta/theta_theme.py" \
      --set THETA_THEMES_DIR $out/share/theta/themes \
      --set-default THETA_SHELL_DIR $out/share/theta/shell \
      --set THETA_ASSETS_DIR $out/share/theta/assets \
      --set THETA_FONTS_DIR ${theta-fonts}/share/fonts/truetype \
      --set THETA_LOCK_SEAL ${theta-plymouth}/share/plymouth/themes/theta/lock-seal.png \
      --set THETA_GLYPH_DIR ${dejavu_fonts}/share/fonts/truetype \
      --set THETA_GSETTINGS_SCHEMAS ${glib.getSchemaPath gsettings-desktop-schemas} \
      --suffix PATH : ${lib.makeBinPath [ quickshell rofi awww mako libnotify librsvg glib procps ]}
  '';
  meta = {
    description = "Theta OS のテーマ切替と Gemini によるアイコン生成";
    mainProgram = "theta-theme";
  };
}
