{ pkgs, config, ... }:
{
  programs.hyprland.enable = true;

  # ログイン画面 (TUI)。起動するセッションを選べ、失敗しても TTY に戻れる
  services.greetd = {
    enable = true;
    settings.default_session = {
      user = "greeter";
      command = builtins.concatStringsSep " " [
        "${pkgs.tuigreet}/bin/tuigreet"
        "--time --remember --remember-session --asterisks"
        "--sessions ${config.services.displayManager.sessionData.desktops}/share/wayland-sessions"
        "--greeting 'Theta OS'"
        # 16 色で、金（yellow）と紺（blue）寄りに
        "--theme 'border=yellow;title=yellow;greet=white;time=yellow;prompt=yellow;input=white;action=blue;button=yellow;container=black'"
      ];
    };
  };

  environment.sessionVariables.NIXOS_OZONE_WL = "1"; # VS Code などを Wayland で

  security.pam.services.hyprlock = { };
  services.gvfs.enable = true;
  services.udisks2.enable = true;
  hardware.graphics.enable = true;

  environment.systemPackages = with pkgs; [
    nautilus
    grim slurp wl-clipboard cliphist
    brightnessctl playerctl pavucontrol
    networkmanagerapplet
  ];
}
