# Google などのアカウント：GNOME オンラインアカウント（GOA）でログインし、
# 予定は evolution-data-server が同期、パスワードやトークンは鍵束（gnome-keyring）が預かる。
# GNOME の画面そのものは入れない。アカウントの追加は小さな窓（gnome-online-accounts-gtk）で、
# 中身はシェルのタブ（予定・メール）が theta-accounts を通して読む。
{ pkgs, ... }:
{
  services.gnome.gnome-online-accounts.enable = true;
  services.gnome.evolution-data-server.enable = true;
  services.gnome.gnome-keyring.enable = true;
  # ログインのパスワードで鍵束を開く（あとで別にパスワードを聞かれない）
  security.pam.services.greetd.enableGnomeKeyring = true;

  environment.systemPackages = [ pkgs.theta-accounts pkgs.gnome-online-accounts-gtk pkgs.seahorse ];
}
