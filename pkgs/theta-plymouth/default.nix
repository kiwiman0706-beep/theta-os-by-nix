# Theta OS の起動画面（Plymouth のテーマ "theta"）。デスクトップの SECURED の紋章を起動ロゴにしたもの
{ lib, stdenvNoCC, python3 }:
stdenvNoCC.mkDerivation {
  pname = "theta-plymouth";
  version = "0.1.0";
  src = lib.fileset.toSource {
    root = ../..;
    fileset = lib.fileset.unions [
      ./render.py ./theta.script
      ../../assets/fonts/oswald_semibold.ttf
      ../../assets/wallpapers/velvet.jpg
      ../../assets/seal/secured.png
    ];
  };
  nativeBuildInputs = [ (python3.withPackages (ps: [ ps.pillow ])) ];
  dontConfigure = true;
  buildPhase = ''
    mkdir -p work
    python3 pkgs/theta-plymouth/render.py work assets/fonts/oswald_semibold.ttf assets/wallpapers/velvet.jpg assets/seal/secured.png
  '';
  installPhase = ''
    d=$out/share/plymouth/themes/theta
    mkdir -p $d
    cp work/*.png $d/
    cat work/boot.script pkgs/theta-plymouth/theta.script > $d/theta.script
    cat > $d/theta.plymouth <<EOT
    [Plymouth Theme]
    Name=Theta
    Description=Theta OS (SECURED caduceus seal)
    ModuleName=script

    [script]
    ImageDir=$d
    ScriptFile=$d/theta.script
    EOT
  '';
}
