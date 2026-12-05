# Theta Music Hatch（Linux 版）：NAS の音楽を再生する Theta Hatch シリーズのアプリ（Flutter）。
# GitHub の Releases の配布物（ふつうの Linux 向けのビルド）を、そのまま NixOS で動くように手直しして入れる。
#   ・autoPatchelfHook：/lib の GTK などを探す部分を、Nix の場所に書き換える
#   ・libmpv は起動してから探す（dlopen）ので、LD_LIBRARY_PATH で渡す
#   ・libdartjni.so（Android 用の JNI。Linux では使わない）が求める libjvm は無くてよい
# 版を上げるとき：version と hash を書き換える（scripts/update-hatch.sh music で自動）
{ lib, stdenv, fetchurl, autoPatchelfHook, makeWrapper, wrapGAppsHook3
, gtk3, glib, pango, cairo, gdk-pixbuf, atk, harfbuzz, libepoxy, fontconfig, zlib, libsecret, mpv-unwrapped }:
stdenv.mkDerivation rec {
  pname = "theta-music-hatch";
  version = "1.10.0";

  src = fetchurl {
    url = "https://github.com/kiwiman0706-beep/Theta.Music.Hatch/releases/download/v${version}/ThetaMusicHatch-${version}-linux-x64.tar.gz";
    hash = "sha256-QCTfGtnwTKRT4YpJ6H/+6LQA6/99Sq+qnhmtMcJ4IuI=";
  };

  nativeBuildInputs = [ autoPatchelfHook makeWrapper wrapGAppsHook3 ];
  buildInputs = [ gtk3 glib pango cairo gdk-pixbuf atk harfbuzz libepoxy fontconfig zlib libsecret stdenv.cc.cc.lib ];
  autoPatchelfIgnoreMissingDeps = [ "libjvm.so" ];
  dontWrapGApps = true;   # 下の makeWrapper で 1 回だけ包む

  installPhase = ''
    runHook preInstall
    mkdir -p $out/opt/theta-music-hatch $out/bin $out/share/applications $out/share/icons/hicolor/512x512/apps
    cp -r theta_music data lib share $out/opt/theta-music-hatch/   # share：窓のアイコン（実行ファイルの隣を探す）
    # メニューの項目とアイコンは、窓の app_id（app.thetahatch.music）と同じ名前に（ドックが窓とアプリを結びつけられるように）
    install -Dm644 share/theta-music-hatch.png $out/share/icons/hicolor/512x512/apps/app.thetahatch.music.png
    sed -e "s|^Exec=.*|Exec=$out/bin/theta-music-hatch|" -e "s|^Icon=.*|Icon=app.thetahatch.music|" \
      share/theta-music-hatch.desktop > $out/share/applications/app.thetahatch.music.desktop
    runHook postInstall
  '';

  postFixup = ''
    makeWrapper $out/opt/theta-music-hatch/theta_music $out/bin/theta-music-hatch \
      "''${gappsWrapperArgs[@]}" \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ mpv-unwrapped ]}
  '';

  meta = {
    description = "Theta Music Hatch：NAS の音楽を再生（Theta Hatch シリーズ）";
    homepage = "https://github.com/kiwiman0706-beep/Theta.Music.Hatch";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "theta-music-hatch";
  };
}
