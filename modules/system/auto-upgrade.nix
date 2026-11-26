{ vars, flakeHost, ... }:
{
  # GitHub の既定ブランチ (main) の設定を毎日取り込んで反映する
  system.autoUpgrade = {
    enable = true;
    flake = "${vars.repo}#${flakeHost}";
    flags = [ "--refresh" "-L" ];
    dates = "04:00";
    randomizedDelaySec = "45min";
    allowReboot = false;
  };
}
