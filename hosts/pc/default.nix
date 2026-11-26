# 将来の実機 PC 用
{ ... }:
{
  imports = [ ./hardware-configuration.nix ];

  hardware.enableRedistributableFirmware = true;
  services.fwupd.enable = true;
  hardware.bluetooth.enable = true;
  services.blueman.enable = true;

  # NVIDIA の場合はここに設定を足す (README 参照)
}
