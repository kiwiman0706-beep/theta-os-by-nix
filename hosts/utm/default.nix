# Mac (Apple Silicon) 上の UTM 用 (aarch64)
# VM 設定: Virtualize / Display = virtio-gpu-gl-pci (GPU Supported)
{ ... }:
{
  imports = [ ./hardware-configuration.nix ];

  theta.isVM = true;
  services.qemuGuest.enable = true;
  services.spice-vdagentd.enable = true; # クリップボード共有・解像度自動調整
}
