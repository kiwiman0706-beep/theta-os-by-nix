# Tailscale：Hatch のアプリ（NAS の音楽・本・写真など）は Tailscale 経由で NAS につなぐ
# 初回だけ `sudo tailscale up --operator=$USER` でログイン（ブラウザが開く）
{ vars, ... }:
{
  services.tailscale = {
    enable = true;
    useRoutingFeatures = "client";            # ほかの機器の経路・出口ノードを使える（逆経路の確認をゆるめる）
    extraSetFlags = [ "--operator=${vars.userName}" ];  # 自分のユーザーで操作できる（sudo なしで tailscale）
  };
  networking.firewall.trustedInterfaces = [ "tailscale0" ];
}
