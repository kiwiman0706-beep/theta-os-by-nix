# 作るためのアプリ（絵・写真・図・3D・動画・音楽）
#   LiveUSB では入れない（theta.creative = false。ISO が大きくなりすぎるため）
#   DaVinci Resolve は重くて GPU が要るので、theta.resolve = true の機種だけ（今は pc）
{ config, lib, pkgs, ... }:
let
  x86 = pkgs.stdenv.hostPlatform.isx86_64;
  # その CPU で動かないもの（ARM の UTM など）は自動で外す
  ok = p: lib.meta.availableOn pkgs.stdenv.hostPlatform p;
  # 3D のファイル（STL・OBJ・PLY・glTF・FBX）をダブルクリックで Blender に読み込んで開く（最初の立方体は消す）
  importPy = pkgs.writeText "theta-blender-import.py" ''
    import bpy, sys, os
    f = sys.argv[sys.argv.index("--") + 1]
    e = os.path.splitext(f)[1].lower()
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    ops = {".stl": lambda: bpy.ops.wm.stl_import(filepath=f), ".obj": lambda: bpy.ops.wm.obj_import(filepath=f),
           ".ply": lambda: bpy.ops.wm.ply_import(filepath=f), ".gltf": lambda: bpy.ops.import_scene.gltf(filepath=f),
           ".glb": lambda: bpy.ops.import_scene.gltf(filepath=f), ".fbx": lambda: bpy.ops.import_scene.fbx(filepath=f)}
    ops.get(e, lambda: None)()
    bpy.ops.object.camera_add()
    bpy.context.scene.camera = bpy.context.object
    for w in bpy.context.window_manager.windows:
        for a in w.screen.areas:
            if a.type == "VIEW_3D":
                with bpy.context.temp_override(window=w, area=a, region=a.regions[-1]):
                    bpy.ops.view3d.view_all()
  '';
  modelOpen = pkgs.makeDesktopItem {
    name = "theta-model-open";
    desktopName = "3D モデル（Blender で開く）";
    exec = "blender --python ${importPy} -- %f";
    icon = "blender";
    noDisplay = true;
    mimeTypes = pkgs.theta-thumbnailers.modelTypes ++ [ "application/vnd.fbx" ];
  };
in
{
  options.theta.creative = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "絵・写真・3D・動画・音楽のアプリを入れる";
  };
  options.theta.resolve = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = "DaVinci Resolve（無料版）を入れる。速い GPU のある機種だけ";
  };

  config = lib.mkIf (config.theta.creative && config.theta.apps) {
    environment.systemPackages = lib.filter ok (with pkgs; [
      # 絵・写真・図
      gimp          # 写真の加工（3 系）
      inkscape      # 線の図（ロゴ・アイコン）
      krita         # 絵を描く
      darktable     # RAW 写真の現像
      # 3D・動画・音
      blender
      modelOpen     # STL・OBJ などをダブルクリックで Blender に
      kdePackages.kdenlive # 動画の編集（スマホの動画もそのまま読める）
      audacity      # 音の切り貼り
      # DTM（無料のもの）
      ardour        # 録音と曲作り（DAW）
      surge-xt      # シンセ
      vital         # シンセ（ウェーブテーブル）
      dexed         # FM シンセ（DX7）
      lsp-plugins   # エフェクト一式
      qpwgraph      # 音のつなぎ（PipeWire）を線で見る
      musescore     # 楽譜
      # 録画・画像の拡大・ものづくり
      obs-studio    # 録画・配信
      upscayl       # 画像を AI できれいに大きく（手元で。x86_64 のみ）
      freecad       # 3D の CAD
      kicad-small   # 電子回路の基板（3D の部品モデルは入れない。要れば kicad に）
    ] ++ lib.optionals x86 [
      yabridge yabridgectl # Windows の VST を DAW で使う（Wine で動かす）
    ]) ++ lib.optional (config.theta.resolve && x86) pkgs.davinci-resolve;

    # 開くアプリ：PSD・XCF は GIMP、Krita の絵は Krita、RAW は darktable でも開ける（ふだんは gThumb）、3D は Blender
    xdg.mime.defaultApplications =
      lib.genAttrs [ "image/vnd.adobe.photoshop" "image/x-psd" "application/x-photoshop" "image/x-xcf" ] (_: "gimp.desktop")
      // lib.genAttrs [ "application/x-krita" "image/openraster" ] (_: "org.kde.krita.desktop")
      // lib.genAttrs (pkgs.theta-thumbnailers.modelTypes ++ [ "application/vnd.fbx" ]) (_: "theta-model-open.desktop");

    # DAW がプラグインを見つけられるように（NixOS は /usr/lib を使わないため）
    environment.sessionVariables = let p = d: "$HOME/.${d}:/run/current-system/sw/lib/${d}"; in {
      LV2_PATH = p "lv2";
      VST3_PATH = p "vst3";
      VST_PATH = p "vst";
      CLAP_PATH = p "clap";
      LADSPA_PATH = p "ladspa";
    };
  };
}
