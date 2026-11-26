{ ... }:
{
  programs.waybar = {
    enable = true;
    settings.main = {
      layer = "top";
      position = "top";
      height = 34;
      margin-top = 8;
      margin-left = 14;
      margin-right = 14;
      spacing = 6;

      modules-left = [ "custom/logo" "hyprland/workspaces" "hyprland/window" ];
      modules-center = [ "clock" ];
      modules-right = [ "tray" "pulseaudio" "network" "cpu" "memory" "battery" ];

      "custom/logo" = {
        format = "θ";
        tooltip = false;
        on-click = "rofi -show drun";
      };
      "hyprland/workspaces" = {
        format = "{icon}";
        format-icons = { default = ""; active = ""; };
        persistent-workspaces."*" = 5;
      };
      "hyprland/window" = { max-length = 48; separate-outputs = true; };
      clock = {
        format = "{:%H:%M}";
        format-alt = "{:%Y年%m月%d日 (%a)}";
        tooltip-format = "<tt>{calendar}</tt>";
      };
      pulseaudio = {
        format = "{icon} {volume}%";
        format-muted = "󰝟";
        format-icons.default = [ "" "" "" ];
        on-click = "pavucontrol";
      };
      network = {
        format-wifi = " {signalStrength}%";
        format-ethernet = "󰈀";
        format-disconnected = "󰖪";
        tooltip-format = "{ifname} {ipaddr}";
      };
      cpu = { format = " {usage}%"; interval = 5; };
      memory = { format = " {percentage}%"; interval = 5; };
      battery = {
        format = "{icon} {capacity}%";
        format-icons = [ "" "" "" "" "" ];
        states = { warning = 25; critical = 10; };
      };
      tray.spacing = 8;
    };
  };

  # Stylix の配色に「丸いピル型」の見た目を足す
  stylix.targets.waybar = {
    addCss = true;
    font = "monospace";
  };
}
