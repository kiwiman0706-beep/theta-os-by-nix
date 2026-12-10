# タッチパネルで払う操作（lisgd）。タッチパッドの無い機種（GPD Pocket 2 など）向け
#   Niri：3 本指で左右 → 隣の列へ・3 本指で上下 → デスクトップ・4 本指で上 → 一覧（Super+Tab と同じ）
#   Hyprland：3 本指で左右 → 隣のデスクトップ
#   ・指を払う向きは「中身を動かす」向き（左へ払う → 右の列が出てくる）。タッチパッドと同じ
#   ・画面の向きは lisgd が Wayland から読む（theta.panel の transform に合わせて勝手に回る）
#   ・タッチパネルは /dev/input/theta-touchscreen として見える。ログインしている人だけが読める（uaccess）
#   ・使う機種の hosts/<機種>/default.nix で theta.touchGestures = true;
{ config, lib, pkgs, ... }:
let
  rules = pkgs.writeTextDir "lib/udev/rules.d/70-theta-touchscreen.rules" ''
    # 70 番台：uaccess（ログイン中の人に読む許可）は 73-seat-late より前に付ける
    ACTION=="add|change", SUBSYSTEM=="input", KERNEL=="event*", ENV{ID_INPUT_TOUCHSCREEN}=="1", SYMLINK+="input/theta-touchscreen", TAG+="uaccess"
  '';
  script = pkgs.writeShellApplication {
    name = "theta-touch-gestures";
    runtimeInputs = [ pkgs.lisgd ];
    text = ''
      dev=/dev/input/theta-touchscreen
      if [ ! -r "$dev" ]; then
        echo "$dev が読めない（タッチパネルが無いか、まだ許可が付いていない）"
        exit 0
      fi
      # 書き方：指の数,向き,端,長さ,離したとき,命令
      case "''${1:-}" in
        niri)
          exec lisgd -d "$dev" \
            -g "3,RL,*,*,R,niri msg action focus-column-right" \
            -g "3,LR,*,*,R,niri msg action focus-column-left" \
            -g "3,DU,*,*,R,niri msg action focus-workspace-down" \
            -g "3,UD,*,*,R,niri msg action focus-workspace-up" \
            -g "4,DU,*,*,R,niri msg action toggle-overview" ;;
        hyprland)
          exec lisgd -d "$dev" \
            -g "3,RL,*,*,R,hyprctl dispatch workspace e+1" \
            -g "3,LR,*,*,R,hyprctl dispatch workspace e-1" ;;
        *) echo "使い方：theta-touch-gestures niri|hyprland"; exit 1 ;;
      esac
    '';
  };
in
{
  options.theta.touchGestures = lib.mkEnableOption "タッチパネルで払う操作（lisgd）";

  config = lib.mkIf config.theta.touchGestures {
    services.udev.packages = [ rules ];
    environment.systemPackages = [ script ];
  };
}
