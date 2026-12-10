{ config, lib, pkgs, osConfig, ... }:
let
  isVM = osConfig.theta.isVM or false;
  panel = osConfig.theta.panel or null;
  # VM では、アプリが 3D（vmwgfx など）で作った画像を Hyprland が受け取れず、
  # 「wl_surface.attach に不正な引数」で切断されることがある（kitty・Quickshell が落ちる）。
  # Hyprland 自身には効かせず（効かせると Hyprland が起動できない）、ここから起動するアプリだけを
  # ソフトウェア描画にする。そこから開いたアプリにも引き継がれる
  sw = lib.optionalString isVM "env LIBGL_ALWAYS_SOFTWARE=1 QT_QUICK_BACKEND=software ";
  # VM の窓の大きさが変わったら（画面ドライバーが変化を知らせたら）、Hyprland の解像度を合わせ直し、
  # 落ち着いてから壁紙などを新しい大きさで作り直す
  vmResize = pkgs.writeShellScript "theta-vm-resize" ''
    pending=""
    ${pkgs.systemd}/bin/udevadm monitor --udev --subsystem-match=drm | while read -r line; do
      case "$line" in
        *change*)
          hyprctl keyword monitor ",preferred,auto,1" >/dev/null 2>&1
          [ -n "$pending" ] && kill "$pending" 2>/dev/null
          ( sleep 3; ${sw}theta-theme apply "$(theta-theme current)" >/dev/null 2>&1 ) &
          pending=$!
          ;;
      esac
    done
  '';
in
{
  wayland.windowManager.hyprland = {
    enable = true;
    # 本体は NixOS 側 (programs.hyprland) のものを使う
    package = null;
    portalPackage = null;
    # 0.55 から Lua 形式が既定だが、読みやすい従来形式 (hyprland.conf) で書く
    configType = "hyprlang";
    # 窓の上の細い帯と × （hyprbars）。出す・消すは theta-theme windowbar（システムメニューの WINDOW TITLE BARS）
    plugins = [ pkgs.hyprlandPlugins.hyprbars ];
    systemd.variables = [ "--all" ];

    settings = {
      "$mod" = "SUPER";
      # kitty が起動できない（3D の描画が使えない VM など）ときは、3D を使わない foot を開く
      "$term" = "${sw}kitty || ${sw}foot";
      "$menu" = "${sw}rofi -show drun";
      # ふだんのファイラーは Nautilus（縮小表示・Space でのぞく）。キーボードで速く動くなら Yazi（Super+Ctrl+E）
      "$files" = "${sw}nautilus";
      "$tfiles" = "${sw}kitty --class theta-files -e yazi || ${sw}foot --app-id theta-files yazi";

      # 内蔵の画面を回す・拡大する機種（theta.panel）は、その画面だけ合わせる。つないだ外の画面はそのまま
      monitor = lib.optionals (panel != null) (map (o:
        "${o},preferred,auto,${toString panel.scale},transform,${toString panel.transform}") panel.outputs)
        ++ [ ",preferred,auto,1" ];

      exec-once = [
        "${sw}theta-theme boot" # 壁紙・バー・通知をテーマに合わせて起動
        "fcitx5 -d -r"
        "nm-applet --indicator"
        "tailscale systray" # Tailscale のつながり具合をトレイに
        "wl-paste --watch cliphist store"
      ] ++ lib.optionals (osConfig.theta.touchGestures or false) [
        "theta-touch-gestures hyprland" # タッチパネルを 3 本指で払ってデスクトップを替える
      ] ++ lib.optionals isVM [
        "${vmResize}" # VM の窓の大きさに解像度を合わせる
      ];

      env = [
        "XCURSOR_SIZE,24"
        "QT_QPA_PLATFORM,wayland;xcb"
      ] ++ lib.optionals isVM [
        "WLR_RENDERER_ALLOW_SOFTWARE,1"
      ];

      input = {
        kb_layout = osConfig.theta.keyboard or "jp"; # ホストの theta.keyboard
        follow_mouse = 1;
        sensitivity = 0;
        touchpad.natural_scroll = true;
        # タッチパネルも画面と同じ向きに
        touchdevice.transform = if panel != null then panel.transform else 0;
      };

      general = {
        layout = "dwindle";
        resize_on_border = true;
        extend_border_grab_area = 4; # 窓のふちの外の「つかめる帯」。広いと後ろの窓が押せない（ふつうは 15）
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
        "float on, match:class ^(com.saivert.pwvucontrol|nm-connection-editor|org.gnome.Nautilus)$"
        "float on, match:title ^(Picture-in-Picture)$"
        # アプリが自分から「最大化」して他の窓を隠すのを止める（Super+F の全画面は使える）
        "suppress_event maximize, match:class .*"
      ];

      bind = [
        "$mod, Return, exec, $term"
        "$mod, D, exec, $menu"
        "$mod, W, exec, google-chrome-stable --new-window" # Chrome の新しい窓（動いていなければ起動）
        "$mod, Space, exec, ${sw}theta-theme search" # 上のバーの検索（SECURED 以外は rofi）
        ", XF86Tools, exec, ${sw}theta-theme start" # Super を 1 回だけ押す → スタートメニュー（keyd が F13 = XF86Tools に変える）
        "$mod, Tab, exec, theta-theme overview" # ミッションコントロール（窓を並べて見せる）
        ", XF86LaunchA, exec, theta-theme overview" # Mac の F3（ミッションコントロールのキー）
        "$mod, S, exec, theta-theme stage" # ステージマネージャの入・切
        "$mod, B, exec, theta-theme bars" # 上下左右のバーを一時的に隠す・戻す
        "$mod, slash, exec, theta-theme keys" # キーの一覧（下のバー右の 󰌌 でも）
        "$mod, M, exec, ${sw}theta-theme voice" # 声でアプリを起動（マイク）
        "$mod, E, exec, $files"
        "$mod CTRL, E, exec, $tfiles"
        "$mod, Q, killactive"
        "ALT, Tab, cyclenext"            # 窓を順に切り替える（全画面・浮いた窓の下からも戻れる）
        "ALT, Tab, bringactivetotop"
        "ALT SHIFT, Tab, cyclenext, prev"
        "ALT SHIFT, Tab, bringactivetotop"
        "$mod SHIFT, E, exit"
        "$mod, V, togglefloating"
        "$mod, F, fullscreen"
        "$mod, P, pseudo"
        "$mod, J, layoutmsg, togglesplit"
        "$mod CTRL, L, exec, hyprlock"
        "$mod, T, exec, ${sw}theta-theme menu" # テーマを選ぶ
        "$mod SHIFT, V, exec, cliphist list | rofi -dmenu | cliphist decode | wl-copy"
        # 範囲を選んで、書き込み画面（satty）へ。Enter でコピー、Ctrl+S で ~/Pictures/Screenshots に保存
        ", Print, exec, mkdir -p ~/Pictures/Screenshots && grim -g \"$(slurp)\" - | ${sw}satty -f - -o ~/Pictures/Screenshots/%Y%m%d-%H%M%S.png --copy-command wl-copy --early-exit --actions-on-enter save-to-clipboard"
        "SHIFT, Print, exec, grim - | wl-copy"
        "$mod SHIFT, T, exec, theta-ocr" # 範囲の文字を読み取ってコピー（OCR）
        "$mod SHIFT, R, exec, theta-record" # 画面の録画（もう一度押すと止める）
        "$mod SHIFT, C, exec, hyprpicker -a -n" # 画面の色を拾ってコピー（#RRGGBB）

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

      # トラックパッド：3 本指で上＝ミッションコントロール、3 本指で左右＝隣のデスクトップへ（Mac と同じ）
      gesture = [
        "3, up, dispatcher, exec, theta-theme overview"
        "3, horizontal, workspace"
      ];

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

    # 色・線・角・影・アニメーションは今のテーマのファイルで上書きする
    extraConfig = ''
      source = ${config.xdg.stateHome}/theta/current/hyprland.conf
    '';
  };

  # 画面ロックの見た目は theta-theme が書き出す (hypr/hyprlock.conf)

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
}
