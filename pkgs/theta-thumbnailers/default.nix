# ファイラー（Nautilus・Thunar）の縮小表示を足す道具
#   theta-office-thumbnailer … Word・Excel・PowerPoint（と ODF）。中に縮小画像があればそれ（libgsf）、無ければ LibreOffice で 1 ページ目を絵に
#   theta-text-thumbnailer   … テキスト・Markdown・CSV・JSON・プログラム。最初の 20 行ほどを紙のように描く
# どちらも share/thumbnailers/*.thumbnailer で登録（Nautilus は bwrap の箱の中で動かす：/nix/store と /tmp だけ見える）
{ lib, writeShellApplication, runCommand, libgsf, libreoffice, imagemagick, coreutils, gnused }:
let
  # 箱の中では /etc/fonts が見えないことがあるので、見えなければ今のシステムのものを使う
  fontEnv = ''
    if [ ! -r /etc/fonts/fonts.conf ] && [ -r /run/current-system/etc/fonts/fonts.conf ]; then
      export FONTCONFIG_FILE=/run/current-system/etc/fonts/fonts.conf
    fi
  '';
  office = writeShellApplication {
    name = "theta-office-thumbnailer";
    runtimeInputs = [ libgsf libreoffice imagemagick coreutils ];
    text = ''
      # 使い方：theta-office-thumbnailer 入力 出力.png 大きさ
      in=$1 out=$2 size=''${3:-256}
      gsf-office-thumbnailer -i "$in" -o "$out" -s "$size" 2>/dev/null && [ -s "$out" ] && exit 0
      ${fontEnv}
      t=$(mktemp -d)
      trap 'rm -rf "$t"' EXIT
      export HOME=$t
      cp -- "$in" "$t/doc.''${in##*.}"
      timeout 60 soffice -env:UserInstallation="file://$t/lo" --headless --norestore \
        --convert-to png --outdir "$t" "$t/doc.''${in##*.}" >/dev/null 2>&1
      [ -s "$t/doc.png" ] || exit 1
      magick "$t/doc.png" -background white -flatten -thumbnail "''${size}x''${size}>" "png:$out"
    '';
  };
  text = writeShellApplication {
    name = "theta-text-thumbnailer";
    runtimeInputs = [ imagemagick coreutils gnused ];
    text = ''
      in=$1 out=$2 size=''${3:-256}
      ${fontEnv}
      t=$(mktemp -d)
      trap 'rm -rf "$t"' EXIT
      # 最初の 22 行まで（長い行ははみ出して切れる）。タブは空白に、見えない制御文字は消す
      head -c 8192 -- "$in" | head -n 22 | tr '\t' ' ' | sed 's/[[:cntrl:]]//g' > "$t/head.txt"
      [ -s "$t/head.txt" ] || printf ' ' > "$t/head.txt"
      magick -size 360x480 xc:white \
        -font "Noto-Sans-Mono-CJK-JP" -pointsize 15 -fill '#2b2b2b' \
        -annotate +16+26 "@$t/head.txt" \
        -bordercolor '#c8c8c8' -border 1 \
        -thumbnail "''${size}x''${size}" "png:$out"
    '';
  };
  officeTypes = [
    "application/msword" "application/vnd.ms-excel" "application/vnd.ms-powerpoint"
    "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
    "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
    "application/vnd.openxmlformats-officedocument.presentationml.presentation"
    "application/vnd.oasis.opendocument.text" "application/vnd.oasis.opendocument.spreadsheet"
    "application/vnd.oasis.opendocument.presentation" "application/vnd.oasis.opendocument.graphics"
    "application/rtf"
  ];
  textTypes = [
    "text/plain" "text/markdown" "text/csv" "text/x-log" "application/json" "application/xml" "text/xml"
    "application/x-shellscript" "text/x-python" "text/x-python3" "text/javascript" "application/javascript"
    "text/x-csrc" "text/x-chdr" "text/x-c++src" "text/x-java" "text/x-rust" "text/x-go" "text/css"
    "application/x-yaml" "application/yaml" "application/toml" "text/x-nix" "application/x-desktop" "text/x-ini"
  ];
  entry = exe: args: types: ''
    [Thumbnailer Entry]
    TryExec=${exe}
    Exec=${exe} ${args}
    MimeType=${lib.concatStringsSep ";" types};
  '';
in
runCommand "theta-thumbnailers" { } ''
  mkdir -p $out/bin $out/share/thumbnailers
  ln -s ${office}/bin/* ${text}/bin/* $out/bin/
  cat > $out/share/thumbnailers/theta-office.thumbnailer <<'X'
  ${entry "${office}/bin/theta-office-thumbnailer" "%i %o %s" officeTypes}
  X
  cat > $out/share/thumbnailers/theta-text.thumbnailer <<'X'
  ${entry "${text}/bin/theta-text-thumbnailer" "%i %o %s" textTypes}
  X
  sed -i 's/^ *//' $out/share/thumbnailers/*.thumbnailer
''
