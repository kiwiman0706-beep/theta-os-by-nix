{ lib, flakeHost, ... }:
{
  options.theta.isVM = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = "仮想マシン向けの調整 (ぼかしオフ、ソフトウェア描画許可など) を有効にする";
  };

  # どのホスト設定で動いているかを記録 (rebuild エイリアスが使う)
  config.environment.etc."theta-host".text = flakeHost;
}
