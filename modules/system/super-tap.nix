# Super を 1 回だけ押して離す → スタートメニュー（Windows と同じ）
#   ・keyd が「Super を単独で素早く押して離した」ときだけ F13 を送る。Hyprland・Niri は F13（XF86Tools）を theta-theme start に結ぶ
#   ・Super を押したまま別のキーを押す・0.3 秒より長く押す（Super + マウスで窓を動かすなど）ときは、ふつうの Super のまま
#   ・Niri は Super だけのキーを結べないので、この形にした
#   ・切るときは hosts/<機種>/default.nix で theta.superTapStart = false;
{ config, lib, ... }:
{
  options.theta.superTapStart = lib.mkOption {
    type = lib.types.bool;
    default = !config.theta.isVM; # VM では手元の PC の Super と取り合うので切る
    description = "Super を 1 回だけ押すとスタートメニュー（keyd）";
  };

  config = lib.mkIf (config.theta.superTapStart && config.theta.apps) {
    services.keyd = {
      enable = true;
      keyboards.default = {
        ids = [ "*" ];
        settings = {
          global.overload_tap_timeout = 300;
          main.leftmeta = "overload(meta, f13)";
        };
      };
    };
  };
}
