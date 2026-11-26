# Windows 上の VirtualBox 用
# VM 設定: EFI を有効 / グラフィック = VMSVGA / 3D アクセラレーション = 有効 / VRAM 最大
{ ... }:
{
  imports = [ ./hardware-configuration.nix ];

  theta.isVM = true;
  virtualisation.virtualbox.guest.enable = true;
  virtualisation.virtualbox.guest.dragAndDrop = true;
}
