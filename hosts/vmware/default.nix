# Windows の VMware Workstation Pro 用（x86_64）
# VM 設定: ファームウェア = UEFI / ディスプレイ = 「3D グラフィックスのアクセラレーション」を有効、グラフィックメモリは最大
{ ... }:
{
  imports = [ ./hardware-configuration.nix ];

  theta.isVM = true;
  virtualisation.vmware.guest.enable = true;   # open-vm-tools（解像度の自動調整・時刻・共有フォルダ）
  # Wayland では X11 の仕組みが使えないので、VMware の窓の大きさを画面ドライバー（vmwgfx）へ直接伝える
  environment.etc."vmware-tools/tools.conf".text = ''
    [resolutionKMS]
    enable=true
  '';
}
