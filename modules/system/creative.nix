# 作るためのアプリ（絵・写真・図・3D・動画・音楽）
#   LiveUSB では入れない（theta.creative = false。ISO が大きくなりすぎるため）
#   DaVinci Resolve は重くて GPU が要るので、theta.resolve = true の機種だけ（今は pc）
{ config, lib, pkgs, ... }:
let
  x86 = pkgs.stdenv.hostPlatform.isx86_64;
  # その CPU で動かないもの（ARM の UTM など）は自動で外す
  ok = p: lib.meta.availableOn pkgs.stdenv.hostPlatform p;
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
