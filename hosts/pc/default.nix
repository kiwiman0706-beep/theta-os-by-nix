# 将来の実機 PC 用
{ ... }:
{
  imports = [ ./hardware-configuration.nix ];

  hardware.enableRedistributableFirmware = true;

  # DaVinci Resolve（GPU が要る。NVIDIA なら下の設定も）
  theta.resolve = true;
  # 手元の AI（Ollama＋Alpaca）
  theta.localAI = true;

  # NVIDIA の場合はここに設定を足す (README 参照)
}
