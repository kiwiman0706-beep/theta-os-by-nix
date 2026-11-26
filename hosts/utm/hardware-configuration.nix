# ⚠ 仮のファイルです。
# インストール時に実機 (VM) で
#   sudo nixos-generate-config --root /mnt --show-hardware-config > hosts/utm/hardware-configuration.nix
# を実行して、その内容で置き換えてください。
# (README の手順どおりパーティションに nixos / boot のラベルを付けていれば、このままでも起動します)
{ lib, modulesPath, ... }:
{
  imports = [ (modulesPath + "/installer/scan/not-detected.nix") ];

  boot.initrd.availableKernelModules = [ "xhci_pci" "virtio_pci" "virtio_blk" "virtio_scsi" "usbhid" ];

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
