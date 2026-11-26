{ pkgs, lib, osConfig, ... }:
let
  isVM = osConfig.theta.isVM or false;
in
{
  wayland.windowManager.hyprland = {
    enable = true;
    # 本体は NixOS 側 (programs.hyprland) のものを使う
    package = null;
    portalPackage = null;
    # 0.55 から Lua 形式が既定だが、読みやすい従来形式 (hyprland.conf) で書く
    configType = "hyprlang";
    systemd.variables = [ "--all" ];

    settings = {
      "$mod" = "SUPER";
      "$term" = "kitty";
      "$menu" = "rofi -show drun";
      "$files" = "nautilus";

      monitor = [ ",preferred,auto,1" ];

      exec-once = [
        "fcitx5 -d -r"
        "waybar"
        "nm-applet --indicator"
        "wl-paste --watch cliphist store"
      ];

      env = [
        "XCURSOR_SIZE,24"
        "QT_QPA_PLATFORM,wayland;xcb"
      ] ++ lib.optionals isVM [
        "WLR_RENDERER_ALLOW_SOFTWARE,1"
      ];

      input = {
        kb_layout = "jp"; # US 配列なら "us"
        follow_mouse = 1;
        sensitivity = 0;
        touchpad.natural_scroll = true;
      };

      general = {
        gaps_in = 6;
        gaps_out = 14;
        border_size = 2;
        layout = "dwindle";
        resize_on_border = true;
      };

      decoration = {
        rounding = 14;
        active_opacity = 1.0;
        inactive_opacity = 0.92;
        blur = {
          enabled = !isVM; # VM では重いので切る
          size = 8;
          passes = 3;
          new_optimizations = true;
          vibrancy = 0.2;
        };
        shadow = {
          enabled = true;
          range = 18;
          render_power = 3;
        };
      };

      animations = {
        enabled = true;
        bezier = [
          "smooth, 0.25, 1, 0.5, 1"
          "overshot, 0.05, 0.9, 0.1, 1.08"
        ];
        animation = [
          "windows, 1, 5, overshot, popin 80%"
          "windowsOut, 1, 4, smooth, popin 80%"
          "border, 1, 8, default"
          "fade, 1, 5, smooth"
          "workspaces, 1, 5, smooth, slidefade 20%"
        ];
      };

      dwindle = {
        preserve_split = true;
      };

      misc = {
        disable_hyprland_logo = true;
        disable_splash_rendering = true;
      };

      cursor.no_hardware_cursors = isVM;

      windowrule = [
        "float on, match:class ^(pavucontrol|nm-connection-editor|org.gnome.Nautilus)$"
        "float on, match:title ^(Picture-in-Picture)$"
      ];

      bind = [
        "$mod, Return, exec, $term"
        "$mod, D, exec, $menu"
        "$mod, E, exec, $files"
        "$mod, Q, killactive"
        "$mod SHIFT, E, exit"
        "$mod, V, togglefloating"
        "$mod, F, fullscreen"
        "$mod, P, pseudo"
        "$mod, J, layoutmsg, togglesplit"
        "$mod CTRL, L, exec, hyprlock"
        "$mod SHIFT, V, exec, cliphist list | rofi -dmenu | cliphist decode | wl-copy"
        ", Print, exec, grim -g \"$(slurp)\" - | wl-copy"
        "SHIFT, Print, exec, grim - | wl-copy"

        "$mod, left, movefocus, l"
        "$mod, right, movefocus, r"
        "$mod, up, movefocus, u"
        "$mod, down, movefocus, d"
        "$mod SHIFT, left, movewindow, l"
        "$mod SHIFT, right, movewindow, r"
        "$mod SHIFT, up, movewindow, u"
        "$mod SHIFT, down, movewindow, d"
      ] ++ (builtins.concatLists (builtins.genList (i:
        let ws = toString (i + 1); in [
          "$mod, ${ws}, workspace, ${ws}"
          "$mod SHIFT, ${ws}, movetoworkspace, ${ws}"
        ]) 9));

      bindm = [
        "$mod, mouse:272, movewindow"
        "$mod, mouse:273, resizewindow"
      ];

      bindel = [
        ", XF86AudioRaiseVolume, exec, wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"
        ", XF86AudioLowerVolume, exec, wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"
        ", XF86MonBrightnessUp, exec, brightnessctl s 5%+"
        ", XF86MonBrightnessDown, exec, brightnessctl s 5%-"
      ];
      bindl = [
        ", XF86AudioMute, exec, wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"
        ", XF86AudioPlay, exec, playerctl play-pause"
        ", XF86AudioNext, exec, playerctl next"
        ", XF86AudioPrev, exec, playerctl previous"
      ];
    };
  };

  # 画面ロック
  programs.hyprlock = {
    enable = true;
    settings = {
      general.hide_cursor = true;
      label = [{
        text = "$TIME";
        font_size = 72;
        position = "0, 120";
        halign = "center";
        valign = "center";
      }];
    };
  };

  # 5 分で画面ロック、10 分で画面オフ
  services.hypridle = {
    enable = true;
    settings = {
      general = {
        lock_cmd = "pidof hyprlock || hyprlock";
        before_sleep_cmd = "loginctl lock-session";
        after_sleep_cmd = "hyprctl dispatch dpms on";
      };
      listener = [
        { timeout = 300; on-timeout = "loginctl lock-session"; }
        { timeout = 600; on-timeout = "hyprctl dispatch dpms off"; on-resume = "hyprctl dispatch dpms on"; }
      ];
    };
  };

  services.hyprpaper.enable = true; # 壁紙は Stylix が設定
}
