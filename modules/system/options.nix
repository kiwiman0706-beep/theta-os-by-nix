{ lib, flakeHost, ... }:
{
  options.theta.isVM = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = "仮想マシン向けの調整 (ぼかしオフ、ソフトウェア描画許可など) を有効にする";
  };

  options.theta.keyboard = lib.mkOption {
    type = lib.types.enum [ "jp" "us" ];
    default = "jp";
    description = "キーボードの配列（jp = JIS、us = US）。Hyprland・日本語入力・文字の画面・ログイン画面に効く";
  };

  # 内蔵の画面の向きと拡大率（GPD Pocket のように、縦向きの部品を横にして使う機種など）
  options.theta.panel = lib.mkOption {
    type = lib.types.nullOr (lib.types.submodule {
      options = {
        outputs = lib.mkOption { type = lib.types.listOf lib.types.str; description = "内蔵の画面の名前の候補（DSI-1、eDP-1 など。無い名前は無視される）"; };
        transform = lib.mkOption { type = lib.types.ints.between 0 3; default = 0; description = "回す向き：0 そのまま、1 = 90 度、2 = 180 度、3 = 270 度（時計回り）"; };
        scale = lib.mkOption { type = lib.types.float; default = 1.0; description = "拡大率"; };
        niriTransform = lib.mkOption { type = lib.types.nullOr (lib.types.ints.between 0 3); default = null; description = "Niri だけ別の向きにする（null = transform と同じ）。Niri はカーネルの panel_orientation も自分で足すので、それを付けた機種は 0"; };
      };
    });
    default = null;
  };

  options.theta.apps = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "ふだんのアプリ（ブラウザ・開発・Office・1Password など）を入れる。false はインストール用の軽い USB（live-mini-iso）";
  };

  # どのホスト設定で動いているかを記録 (rebuild エイリアスが使う)
  config.environment.etc."theta-host".text = flakeHost;
}
