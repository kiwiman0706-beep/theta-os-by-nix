# ふだんの道具：メモ・文書・パスワード・同期・メールとカレンダー（TUI）・手元の AI
{ config, lib, pkgs, vars, ... }:
let
  ok = p: lib.meta.availableOn pkgs.stdenv.hostPlatform p; # その CPU で動かないもの（ARM の UTM など）は外す
in
{
  options.theta.localAI = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = "手元で動く LLM（Ollama）とチャットの画面（Alpaca）を入れる。GPU のある機種だけ";
  };

  config = lib.mkIf config.theta.apps {
    environment.systemPackages = lib.filter ok (with pkgs; [
      obsidian                  # Markdown のメモ（ファイルは手元に）
      onlyoffice-desktopeditors # Word・Excel の形式がずれにくい Office（x86_64 のみ）
      # メールとカレンダーをターミナルで（README の「メールとカレンダー（TUI）」）
      aerc                      # メール（軽い。Gmail はアプリ パスワードで）
      neomutt                   # メール（昔からの定番。何でも設定できる）
      gcalcli                   # Google カレンダー
      libsecret                 # secret-tool：パスワードを鍵束に入れて、aerc・neomutt から読む
    ]) ++ lib.optional config.theta.localAI pkgs.alpaca;

    # ── 1Password（公式の Linux 版）：アプリと op コマンド。Chrome の拡張とつながり、指紋・システムの認証で開ける
    programs._1password.enable = true;
    programs._1password-gui = {
      enable = true;
      polkitPolicyOwners = [ vars.userName ];
    };

    # ── Syncthing：クラウドを通さずに、PC・NAS・スマホでフォルダを同期（設定は http://127.0.0.1:8384）
    services.syncthing = {
      enable = true;
      user = vars.userName;
      dataDir = "/home/${vars.userName}";
      configDir = "/home/${vars.userName}/.config/syncthing";
      openDefaultPorts = true; # 同じ LAN の機器を見つける
    };

    # ── 手元の AI（theta.localAI = true の機種だけ）：Ollama がモデルを動かし、Alpaca で話す。外には何も送らない
    services.ollama = lib.mkIf config.theta.localAI {
      enable = true;
      # NVIDIA なら package = pkgs.ollama-cuda; AMD なら pkgs.ollama-rocm（hosts/pc に）
    };

    # ── Speech Note（声を文字に。Whisper をオフラインで）は Nix に無いので、Flathub から入れる
    systemd.services.theta-flatpaks = lib.mkIf config.services.flatpak.enable {
      description = "Flathub のアプリを入れる（Speech Note）";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" "flathub.service" ];
      path = [ pkgs.flatpak ];
      script = ''
        flatpak info net.mkiol.SpeechNote >/dev/null 2>&1 || flatpak install -y --noninteractive flathub net.mkiol.SpeechNote
      '';
      serviceConfig = { Type = "oneshot"; Restart = "on-failure"; RestartSec = 300; };
    };
  };
}
