# Niri（2 つめのセッション）の設定。キーは Hyprland のセッションとなるべく同じ。色は theta-theme が書く niri.kdl
#   Niri の考え方：窓は横一列に並び、画面の外へ流れる（Super+←→ で移る）。デスクトップは縦に積む（Super+↑↓・1〜9）
{ config, lib, osConfig, ... }:
let
  kb = osConfig.theta.keyboard or "jp";
  panel = osConfig.theta.panel or null;
  isVM = osConfig.theta.isVM or false;
  touch = osConfig.theta.touchGestures or false;
  state = "${config.xdg.stateHome}/theta";
  cur = "${state}/current";
  # Hyprland の transform（0〜3、90 度ずつ）を Niri の書き方に
  rot = { "0" = "normal"; "1" = "90"; "2" = "180"; "3" = "270"; };
  outputs = lib.optionalString (panel != null) (lib.concatMapStrings (o: ''
    output "${o}" {
        transform "${rot.${toString (if panel.niriTransform != null then panel.niriTransform else panel.transform)}}"
        scale ${toString panel.scale}
    }
  '') panel.outputs);
  ws = lib.concatMapStrings (i: let n = toString i; in ''
        Mod+${n} { focus-workspace ${n}; }
        Mod+Shift+${n} { move-column-to-workspace ${n}; }
  '') (lib.range 1 9);
in
{
  # 色の部分は先に用意しておく（無いと Niri が設定を読めない。中身は theta-theme apply が書く）
  # current は theta-theme apply が symlink として丸ごと差し替える場所なので、
  # ここで mkdir -p current とすると本物のディレクトリになってしまい、
  # 次の apply の os.replace が「ディレクトリです」で失敗する（初めてのログインで再現）。
  # 無いときは current 自体ではなく置き場を作って symlink でつなぐ
  home.activation.thetaNiri = lib.hm.dag.entryBetween [ "thetaTheme" ] [ "writeBoundary" ] ''
    if [ ! -e ${cur} ] && [ ! -L ${cur} ]; then
      run mkdir -p ${state}/render/_boot
      run touch ${state}/render/_boot/niri.kdl
      run ln -s ${state}/render/_boot ${cur}
    fi
    [ -e ${cur}/niri.kdl ] || run touch ${cur}/niri.kdl
  '';

  xdg.configFile."niri/config.kdl".text = ''
    // Theta OS：Niri のセッション（Home Manager が書く。手で直すなら modules/home/niri.nix）
    include "${cur}/niri.kdl"

    input {
        keyboard {
            xkb {
                layout "${kb}"
            }
        }
        touchpad {
            tap
            natural-scroll
        }
        focus-follows-mouse max-scroll-amount="0%"
    }

    ${outputs}

    layout {
        gaps 4 // Hyprland と同じく詰める（小さな画面で無駄なく）
        center-focused-column "never"
        preset-column-widths {
            proportion 0.33333
            proportion 0.5
            proportion 0.66667
        }
        default-column-width { proportion 0.5; }
        border { off; }
    }

    // アプリが自分で上の帯（タイトルバー）を描かない（kitty などが二重の帯を出さない）
    prefer-no-csd

    // 枠の色の板を窓の後ろに敷かない（透ける端末の後ろが金茶色に塗られるのを防ぐ）
    window-rule {
        draw-border-with-background false
    }

    // 壁紙は概観（Super+Tab）でも後ろに出す
    layer-rule {
        match namespace="^(awww|swww)"
        place-within-backdrop true
    }

    hotkey-overlay {
        skip-at-startup
    }
    screenshot-path "~/Pictures/Screenshots/%Y%m%d-%H%M%S.png"

    environment {
        QT_QPA_PLATFORM "wayland;xcb"
        ${lib.optionalString isVM ''LIBGL_ALWAYS_SOFTWARE "1"''}
    }

    spawn-at-startup "theta-theme" "boot"
    spawn-at-startup "fcitx5" "-d" "-r"
    spawn-at-startup "nm-applet" "--indicator"
    spawn-at-startup "sh" "-c" "wl-paste --watch cliphist store"
    ${lib.optionalString touch ''spawn-at-startup "theta-touch-gestures" "niri" // タッチパネルを払う操作''}

    binds {
        Mod+Return { spawn "sh" "-c" "kitty || foot"; }
        Mod+D { spawn "rofi" "-show" "drun"; }
        Mod+W { spawn "google-chrome-stable" "--new-window"; } // Chrome の新しい窓（動いていなければ起動）
        Mod+Space { spawn "theta-theme" "search"; }
        XF86Tools { spawn "theta-theme" "start"; } // Super を 1 回だけ押す → スタートメニュー（keyd）
        Mod+M { spawn "theta-theme" "voice"; }
        Mod+E { spawn "nautilus"; }
        Mod+Ctrl+E { spawn "sh" "-c" "kitty --class theta-files -e yazi || foot --app-id theta-files yazi"; }
        Mod+T { spawn "theta-theme" "menu"; }
        Mod+Shift+V { spawn "sh" "-c" "cliphist list | rofi -dmenu | cliphist decode | wl-copy"; }
        Mod+Ctrl+L { spawn "hyprlock"; }
        Mod+Shift+T { spawn "theta-ocr"; }
        Mod+Shift+R { spawn "theta-record"; }
        Mod+Shift+C { spawn "hyprpicker" "-a" "-n"; }
        Mod+Shift+Slash { show-hotkey-overlay; }

        Mod+Q { close-window; }
        Mod+Shift+E { quit; }
        Mod+Tab { toggle-overview; }
        Mod+B { spawn "theta-theme" "bars"; }
        Mod+F { maximize-column; }
        Mod+Shift+F { fullscreen-window; }
        Mod+V { toggle-window-floating; }
        Mod+R { switch-preset-column-width; }
        Mod+C { center-column; }
        Mod+Comma { consume-window-into-column; }
        Mod+Period { expel-window-from-column; }

        Mod+Left { focus-column-left; }
        Mod+Right { focus-column-right; }
        Mod+Up { focus-window-or-workspace-up; }
        Mod+Down { focus-window-or-workspace-down; }
        Mod+Shift+Left { move-column-left; }
        Mod+Shift+Right { move-column-right; }
        Mod+Shift+Up { move-window-up-or-to-workspace-up; }
        Mod+Shift+Down { move-window-down-or-to-workspace-down; }
        Mod+WheelScrollDown cooldown-ms=150 { focus-workspace-down; }
        Mod+WheelScrollUp cooldown-ms=150 { focus-workspace-up; }
        Mod+WheelScrollRight { focus-column-right; }
        Mod+WheelScrollLeft { focus-column-left; }
    ${ws}
        Print { screenshot; }
        Shift+Print { screenshot-screen; }

        XF86AudioRaiseVolume allow-when-locked=true { spawn "wpctl" "set-volume" "-l" "1" "@DEFAULT_AUDIO_SINK@" "5%+"; }
        XF86AudioLowerVolume allow-when-locked=true { spawn "wpctl" "set-volume" "@DEFAULT_AUDIO_SINK@" "5%-"; }
        XF86AudioMute allow-when-locked=true { spawn "wpctl" "set-mute" "@DEFAULT_AUDIO_SINK@" "toggle"; }
        XF86AudioPlay allow-when-locked=true { spawn "playerctl" "play-pause"; }
        XF86AudioNext allow-when-locked=true { spawn "playerctl" "next"; }
        XF86AudioPrev allow-when-locked=true { spawn "playerctl" "previous"; }
        XF86MonBrightnessUp allow-when-locked=true { spawn "brightnessctl" "s" "5%+"; }
        XF86MonBrightnessDown allow-when-locked=true { spawn "brightnessctl" "s" "5%-"; }
        XF86LaunchA { toggle-overview; }
    }
  '';
}
