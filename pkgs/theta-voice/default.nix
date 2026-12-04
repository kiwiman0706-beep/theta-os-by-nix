# 声でアプリを起動する小道具（theta_voice.py を参照）。聞き取りは Vosk（オフライン）。
# Vosk は nixpkgs に無いので、公式の wheel（libvosk.so 入り）をそのまま使う
{ lib, stdenv, python3, fetchurl, autoPatchelfHook, makeWrapper, pipewire }:
let
  wheels = {
    x86_64-linux = {
      name = "vosk-0.3.45-py3-none-manylinux_2_12_x86_64.manylinux2010_x86_64.whl";
      hash = "sha256:25e025093c4399d7278f543568ed8cc5460ac3a4bf48c23673ace1e25d26619f";
    };
    aarch64-linux = {
      name = "vosk-0.3.45-py3-none-manylinux2014_aarch64.whl";
      hash = "sha256:54efb47dd890e544e9e20f0316413acec7f8680d04ec095c6140ab4e70262704";
    };
  };
  w = wheels.${stdenv.hostPlatform.system};
  vosk = python3.pkgs.buildPythonPackage {
    pname = "vosk";
    version = "0.3.45";
    format = "wheel";
    src = fetchurl {
      url = "https://files.pythonhosted.org/packages/py3/v/vosk/${w.name}";
      inherit (w) hash;
    };
    nativeBuildInputs = [ autoPatchelfHook ];
    buildInputs = [ stdenv.cc.cc.lib ];
    dependencies = with python3.pkgs; [ cffi requests tqdm srt websockets ];
    pythonImportsCheck = [ "vosk" ];
  };
  py = python3.withPackages (p: [ vosk p.pykakasi ]);
in
stdenv.mkDerivation {
  pname = "theta-voice";
  version = "0.1.0";
  src = ./.;
  nativeBuildInputs = [ makeWrapper ];
  dontBuild = true;
  installPhase = ''
    install -Dm644 theta_voice.py $out/lib/theta/theta_voice.py
    makeWrapper ${py}/bin/python3 $out/bin/theta-voice \
      --add-flags "-I $out/lib/theta/theta_voice.py" \
      --suffix PATH : ${lib.makeBinPath [ pipewire ]}
  '';
  meta.mainProgram = "theta-voice";
}
