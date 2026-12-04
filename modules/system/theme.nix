# テーマは theta-theme がその場で切り替える（themes/*.json）。ここでは土台だけ入れる
{ pkgs, lib, config, ... }:
{
  fonts.packages = [ pkgs.theta-fonts ];

  environment.systemPackages = with pkgs; [
    theta-theme
    quickshell          # バーとデスクトップの部品 (shell/*.qml)
    adw-gtk3            # GTK3 アプリを libadwaita 風にし、テーマの色を効かせる
    papirus-icon-theme  # Gemini でまだ描いていないアイコンの代わり
    bibata-cursors
    hyprlock
    fd                  # 上のバーの検索で、ファイルを名前で探す
    zenity              # 小さな入力・ファイル選択の窓（タブの名前変更・フォルダ選び・DeskHatch の取り込み）
  ];

  programs.dconf.enable = true; # gsettings でダーク／ライト・アイコンを切り替える

  # VM ではぼかしを切るなど、テーマの書き出しを軽くする
  environment.sessionVariables = lib.mkIf config.theta.isVM { THETA_VM = "1"; };
}
