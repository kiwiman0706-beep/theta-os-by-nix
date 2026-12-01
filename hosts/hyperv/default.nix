# Windows の Hyper-V 用（第 2 世代 VM、x86_64）
# Hyper-V は Linux に 3D（GPU）を渡せないので、描画はすべてソフトウェア。
# Hyprland が重い・起動しないときのために、ソフトウェア描画で確実に動く Sway を予備のセッションとして入れる。
{ pkgs, lib, ... }:
{
  imports = [ ./hardware-configuration.nix ];

  theta.isVM = true;
  virtualisation.hypervGuest.enable = true;   # hv_vmbus・ストレージ・ネット・画面（hyperv_drm）
  boot.kernelParams = [ "video=Virtual-1:1920x1080" ];

  # ── 予備のセッション：Sway（ソフトウェア描画）
  # ログイン画面（tuigreet）で F3 などからセッションを選ぶと出てくる
  programs.sway = {
    enable = true;
    wrapperFeatures.gtk = true;
    extraSessionCommands = ''
      export WLR_RENDERER=pixman
      export WLR_NO_HARDWARE_CURSORS=1
      export QT_QUICK_BACKEND=software
    '';
    extraPackages = with pkgs; [ foot ];
  };
  environment.etc."sway/config.d/theta.conf".text = ''
    # Theta の予備セッション（Hyprland の代わり）
    set $mod Mod4
    input type:keyboard xkb_layout jp
    default_border pixel 2
    gaps inner 8
    gaps outer 12
    bindsym $mod+Return exec kitty || foot
    bindsym $mod+d exec rofi -show drun
    bindsym $mod+t exec theta-theme menu
    bindsym $mod+q kill
    exec theta-theme boot
    exec fcitx5 -d -r
  '';
}
