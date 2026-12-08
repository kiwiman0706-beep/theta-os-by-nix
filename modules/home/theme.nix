# theta-theme が書き出した「今のテーマ」の設定を、各アプリが読むようにつなぐ
{ config, pkgs, lib, ... }:
let
  state = "${config.xdg.stateHome}/theta";
  cur = "${state}/current";
  link = file: config.lib.file.mkOutOfStoreSymlink "${cur}/${file}";
in
{
  xdg.configFile = {
    "mako/config".source = link "mako.conf";
    "gtk-3.0/gtk.css".source = link "gtk.css";
    "gtk-4.0/gtk.css".source = link "gtk.css";
    "hypr/hyprlock.conf".source = link "hyprlock.conf";
  };

  # 初回やソフトの更新のあとに、今のテーマを書き出し直す（ログイン前でも設定がそろうように）
  home.activation.thetaTheme = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    mkdir -p ${state}
    run ${pkgs.theta-theme}/bin/theta-theme apply \
      "$(cat ${state}/theme 2>/dev/null || echo secured)" --no-reload >${state}/activation.log 2>&1 || true
  '';

  home.pointerCursor = {
    package = pkgs.bibata-cursors;
    name = "Bibata-Modern-Ice";
    size = 24;
    hyprcursor.enable = true;
  };
}
