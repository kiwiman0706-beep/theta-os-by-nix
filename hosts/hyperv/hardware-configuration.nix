# ⚠ 仮のファイルです。
# インストール時に Hyper-V の VM で
#   sudo nixos-generate-config --root /mnt --show-hardware-config > hosts/hyperv/hardware-configuration.nix
# を実行して、その内容で置き換えてください。
# (README の手順どおりパーティションに nixos / boot のラベルを付けていれば、このままでも起動します)
{ lib, modulesPath, ... }:
{
  imports = [ (modulesPath + "/installer/scan/not-detected.nix") ];

  boot.initrd.availableKernelModules = [ "sd_mod" "sr_mod" "hv_vmbus" "hv_storvsc" ];

  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    fsType = "ext4";
  };
  fileSystems."/boot" = {
    device = "/dev/disk/by-label/boot";
    fsType = "vfat";
    options = [ "fmask=0077" "dmask=0077" ];
  };

  swapDevices = [ ];
}
