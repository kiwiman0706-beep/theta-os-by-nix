# 2 つめのセッション：Niri（窓を横に並べて流す、軽い Wayland のデスクトップ）。ログイン画面で選ぶ
#   バー・ドック・通知・テーマはそのまま。Hyprland だけの機能（ミッションコントロール → Niri の概観、ステージマネージャ、窓の帯と ×）は違う
{ pkgs, ... }:
{
  programs.niri.enable = true;
  environment.systemPackages = [ pkgs.xwayland-satellite ]; # X11 のアプリ（Steam など）を Niri で動かす
}
