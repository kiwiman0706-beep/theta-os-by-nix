# Windows のアプリ（Wine）：Bottles と、Office 2007 を入れる手助け（theta-office2007）
#   x86_64 だけ。Proton（Steam）はゲーム用なので、ふつうのアプリはこちらで
#   Office の中身（インストーラー・プロダクトキー）はリポジトリに入れない。手元の CD やファイルから入れる
{ config, lib, pkgs, ... }:
let
  wine = pkgs.wineWow64Packages.stagingFull;

  # Windows のフォント名 → 手元のフォント（形と幅が近いもの）。Wine の中でだけ効く
  subs = {
    "MS Gothic" = "Noto Sans CJK JP";        "ＭＳ ゴシック" = "Noto Sans CJK JP";
    "MS PGothic" = "Noto Sans CJK JP";       "ＭＳ Ｐゴシック" = "Noto Sans CJK JP";
    "MS UI Gothic" = "Noto Sans CJK JP";
    "MS Mincho" = "Noto Serif CJK JP";       "ＭＳ 明朝" = "Noto Serif CJK JP";
    "MS PMincho" = "Noto Serif CJK JP";      "ＭＳ Ｐ明朝" = "Noto Serif CJK JP";
    "Meiryo" = "Noto Sans CJK JP";           "メイリオ" = "Noto Sans CJK JP";
    "Meiryo UI" = "Noto Sans CJK JP";
    "Yu Gothic" = "Noto Sans CJK JP";        "游ゴシック" = "Noto Sans CJK JP";
    "Yu Mincho" = "Noto Serif CJK JP";       "游明朝" = "Noto Serif CJK JP";
    "Calibri" = "Carlito";                   "Cambria" = "Caladea";
    "Arial" = "Liberation Sans";             "Times New Roman" = "Liberation Serif";
    "Courier New" = "Liberation Mono";
  };
  # 置き換えの表を .reg にして（日本語の名前があるので UTF-16）、regedit で一度に入れる
  regText = "Windows Registry Editor Version 5.00\r\n\r\n[HKEY_LOCAL_MACHINE\\Software\\Microsoft\\Windows NT\\CurrentVersion\\FontSubstitutes]\r\n"
    + lib.concatStrings (lib.mapAttrsToList (k: v: "\"${k}\"=\"${v}\"\r\n") subs);
  fontsReg = pkgs.runCommand "theta-office-fonts.reg" { text = regText; passAsFile = [ "text" ]; } ''
    ${pkgs.python3}/bin/python3 -c 'import sys; open(sys.argv[2], "w", encoding="utf-16", newline="").write(open(sys.argv[1], encoding="utf-8").read())' "$textPath" "$out"
  '';

  office = pkgs.writeShellApplication {
    name = "theta-office2007";
    runtimeInputs = [ wine pkgs.winetricks pkgs.theta-extra pkgs.findutils ];
    text = ''
      # 使い方：theta-office2007 /path/to/setup.exe   … 初回は下ごしらえをしてから、インストーラーを動かす
      #         theta-office2007                      … 下ごしらえだけ（または済んでいるか確かめる）
      #         theta-office2007 export [フォルダ]     … 入れた Office を追加パック（office2007.tar.zst）にして USB へ
      #                                                 （ほかの PC には netinstall のチェックボックスか theta-extra install で）
      export WINEPREFIX="''${WINEPREFIX:-$HOME/.local/share/wine/office2007}"
      if [ "''${1:-}" = export ]; then
        [ -f "$WINEPREFIX/.theta-ready" ] || { echo "まだ Office が入っていません"; exit 1; }
        wineserver -k 2>/dev/null || true   # 動いている Office を止めてから固める
        cd "$HOME"
        # Wine の箱と、Wine が作った START の項目・メニュー・アイコン
        mapfile -t paths < <(
          printf '%s\n' "''${WINEPREFIX#"$HOME"/}"
          for p in .local/share/applications/wine .config/menus/applications-merged .local/share/desktop-directories; do
            [ -e "$p" ] && find "$p" -maxdepth 3 -iname '*wine*' -prune
          done
          [ -d .local/share/icons/hicolor ] && find .local/share/icons/hicolor -name '*.0.png'
        )
        exec theta-extra export ''${2:+-o "$2"} office2007 "Office 2007 (Wine)" "Word, Excel, PowerPoint 2007" "''${paths[@]}"
      fi
      export WINEDEBUG=-all
      export WINE64=wine   # NixOS の Wine は新しい WoW64（1 本の wine で 32・64 ビット）。winetricks に教える
      if [ ! -f "$WINEPREFIX/.theta-ready" ]; then
        echo "== Office 用の Wine の箱を作る：$WINEPREFIX"
        mkdir -p "$(dirname "$WINEPREFIX")"
        # Office 2007 は .NET・IE の部品が要らないので、Mono・Gecko を入れるかの問いを出さない
        WINEDLLOVERRIDES="mscoree,mshtml=" wineboot -i
        echo "== 部品を入れる（msxml6・riched20。Microsoft から取ってくる）"
        winetricks -q msxml6 riched20 || echo "!! 部品が入らなかった（ネットを確かめて、あとで winetricks msxml6 riched20）"
        echo "== フォントの置き換え（MS 明朝・MS ゴシック・Calibri など）"
        wine regedit /S ${fontsReg}
        wineboot -s; wineserver -w   # 終わらせて、設定をファイルに書き出す
        touch "$WINEPREFIX/.theta-ready"
      fi
      if [ $# -gt 0 ]; then
        echo "== インストーラーを動かす：$1"
        wine "$1"
        wineboot -s; wineserver -w
        echo "== 完了。START に Word・Excel・PowerPoint が出ます（出ないときはログアウトして入り直す）"
      else
        echo "下ごしらえは済んでいます。インストーラーを渡してください：theta-office2007 /path/to/setup.exe"
      fi
    '';
  };
in
{
  # 文書のフォント：Office の既定のフォントと幅が同じもの（LibreOffice でもレイアウトがずれにくい）
  fonts.packages = with pkgs; [ carlito caladea liberation_ttf ];
  fonts.fontconfig.localConf = ''
    <?xml version="1.0"?>
    <!DOCTYPE fontconfig SYSTEM "fonts.dtd">
    <fontconfig>
      ${lib.concatStrings (lib.mapAttrsToList (k: v: ''
      <alias binding="same"><family>${k}</family><prefer><family>${v}</family></prefer></alias>
      '') subs)}
    </fontconfig>
  '';

  environment.systemPackages = lib.optionals (config.theta.apps && pkgs.stdenv.hostPlatform.isx86_64) [
    pkgs.bottles   # Windows のアプリを、箱（ボトル）ごとに GUI で入れる
    wine
    pkgs.winetricks
    office
  ];
}
