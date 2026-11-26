# Theta Home Hatch と同じ見出し・等幅の書体（SIL Open Font License）
{ lib, stdenvNoCC }:
stdenvNoCC.mkDerivation {
  pname = "theta-fonts";
  version = "1.0";
  src = ../assets/fonts;
  installPhase = ''
    install -Dm644 -t $out/share/fonts/truetype *.ttf
    install -Dm644 -t $out/share/licenses/theta-fonts *.txt
  '';
  meta.license = lib.licenses.ofl;
}
