# NAS（Synology など）の共有フォルダを、Tailscale 越しに ~/NAS/<共有名> へつなぐ（SMB）
#   ・起動したら NAS から共有フォルダの一覧を取り、全部を「触ったときにつなぐ」形（automount）で置く
#     → フォルダを開いた瞬間につながり、10 分使わないと切れる。ファイルは開いたものだけ読みに行く（手元にコピーは残らない）
#   ・NAS が見えない（Tailscale が切れている）ときは、30 秒ごとにやり直す。起動は待たせない
#   ・ユーザー名とパスワードはリポジトリに書かない。機種ごとに root だけが読めるファイルを自分で作る：
#       sudo install -m 600 /dev/null /etc/nixos/smb-<NAS の名前>
#       sudoedit /etc/nixos/smb-<NAS の名前>      ← 2 行：username=…  と  password=…
#     ファイルが無ければ何もしない
#   ・使う機種の hosts/<機種>/default.nix で theta.nas.host = "<Tailscale での NAS の名前>";
{ config, lib, pkgs, vars, ... }:
let
  cfg = config.theta.nas;
  user = vars.userName;
  home = "/home/${user}";
  script = pkgs.writeShellApplication {
    name = "theta-nas-mount";
    runtimeInputs = with pkgs; [ samba cifs-utils systemd coreutils gnugrep gnused util-linux ];
    text = ''
      host=${lib.escapeShellArg cfg.host}
      cred=${lib.escapeShellArg cfg.credentials}
      base=${lib.escapeShellArg "${home}/NAS"}
      if [ ! -r "$cred" ]; then
        echo "$cred が無いので、NAS はつながない（作り方は modules/system/nas.nix の先頭）"
        exit 0
      fi
      # smbclient 用の形に写す（mount.cifs と書き方が少し違う）。/run の中、root だけが読める
      auth=$(mktemp /run/theta-nas-auth.XXXXXX)
      trap 'rm -f "$auth"' EXIT
      sed -n -e 's/^[[:space:]]*username[[:space:]]*=[[:space:]]*/username = /p' \
             -e 's/^[[:space:]]*password[[:space:]]*=[[:space:]]*/password = /p' \
             -e 's/^[[:space:]]*domain[[:space:]]*=[[:space:]]*/domain = /p' "$cred" > "$auth"
      # 共有フォルダの一覧（Disk だけ。名前が $ で終わる隠し共有は除く）
      if ! list=$(smbclient -L "$host" -A "$auth" -g 2>/dev/null); then
        echo "$host の一覧が取れない（Tailscale・パスワードを確かめる）"
        exit 1
      fi
      shares=$(printf '%s\n' "$list" | grep '^Disk|' | cut -d'|' -f2 | grep -v '\$$' || true)
      if [ -z "$shares" ]; then echo "$host に共有フォルダが無い"; exit 1; fi
      install -d -o ${user} -g users "$base"
      uid=$(id -u ${user}); gid=$(id -g ${user})
      printf '%s\n' "$shares" | while IFS= read -r s; do
        dir="$base/$s"
        if findmnt -rn --target "$dir" -o TARGET 2>/dev/null | grep -qx "$dir"; then continue; fi
        install -d -o ${user} -g users "$dir"
        systemd-mount --no-block --automount=yes --timeout-idle-sec=10min -t cifs \
          -o "credentials=$cred,uid=$uid,gid=$gid,file_mode=0644,dir_mode=0755,iocharset=utf8,_netdev,soft" \
          "//$host/$s" "$dir" && echo "つないだ：$dir"
      done
    '';
  };
in
{
  options.theta.nas = lib.mkOption {
    type = lib.types.nullOr (lib.types.submodule {
      options = {
        host = lib.mkOption { type = lib.types.str; description = "NAS の名前（Tailscale の MagicDNS の名前など）"; };
        credentials = lib.mkOption {
          type = lib.types.str;
          default = "/etc/nixos/smb-${cfg.host}";
          description = "ユーザー名とパスワードのファイル（username=…・password=… の 2 行。root だけが読める 600）";
        };
      };
    });
    default = null;
    description = "NAS の共有フォルダを ~/NAS へつなぐ（SMB・Tailscale 越し）";
  };

  config = lib.mkIf (cfg != null) {
    boot.supportedFilesystems = [ "cifs" ];
    environment.systemPackages = [ pkgs.cifs-utils ];
    systemd.services.theta-nas = {
      description = "NAS の共有フォルダを ~/NAS へつなぐ";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" "tailscaled.service" ];
      startLimitIntervalSec = 0;
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = lib.getExe script;
        Restart = "on-failure";
        RestartSec = 30;
      };
    };
  };
}
