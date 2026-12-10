# ファイラー（Nautilus・Thunar）の縮小表示を足す道具
#   theta-office-thumbnailer … Word・Excel・PowerPoint（と ODF）。中に縮小画像があればそれ（libgsf）、無ければ LibreOffice で 1 ページ目を絵に
#   theta-text-thumbnailer   … テキスト・Markdown・CSV・JSON・プログラム。最初の 20 行ほどを紙のように描く
#   theta-audio-thumbnailer  … 音楽のジャケット（ファイルの中の絵）
#   theta-raw-thumbnailer    … カメラの RAW（中の JPEG を取り出す。無ければ現像）
#   theta-psd-thumbnailer    … Photoshop（PSD）・GIMP（XCF）・Krita（KRA）
#   theta-model-thumbnailer  … 3D（STL・OBJ・PLY・glTF・OFF・3MF）を斜めから見た絵に
#   theta-fb2-thumbnailer    … FB2 の電子書籍の表紙
# どちらも share/thumbnailers/*.thumbnailer で登録（Nautilus は bwrap の箱の中で動かす：/nix/store と /tmp だけ見える）
{ lib, writeShellApplication, runCommand, libgsf, libreoffice, imagemagick, coreutils, gnused, ffmpeg-headless, exiftool, unzip, python3 }:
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
  # 小さな道具をまとめて作る（どれも「入力 出力 大きさ」。最後は magick で大きさをそろえる）
  tool = name: inputs: body: writeShellApplication {
    name = "theta-${name}-thumbnailer";
    runtimeInputs = inputs ++ [ imagemagick coreutils ];
    text = ''
      in=$1 out=$2 size=''${3:-256}
      ${fontEnv}
      t=$(mktemp -d)
      trap 'rm -rf "$t"' EXIT
      ${body}
    '';
  };
  fit = ''magick "$t/img" -auto-orient -thumbnail "''${size}x''${size}" "png:$out"'';
  audio = tool "audio" [ ffmpeg-headless ] ''
    ffmpeg -v quiet -i "$in" -an -frames:v 1 -c:v png -f image2 "$t/img" </dev/null
    [ -s "$t/img" ] || exit 1
    ${fit}
  '';
  raw = tool "raw" [ exiftool ] ''
    for tag in JpgFromRaw PreviewImage OtherImage ThumbnailImage; do
      exiftool -b -"$tag" "$in" > "$t/img" 2>/dev/null
      [ -s "$t/img" ] && break
    done
    if [ ! -s "$t/img" ]; then magick "$in" "$t/img.png" && mv "$t/img.png" "$t/img"; fi
    [ -s "$t/img" ] || exit 1
    ${fit}
  '';
  psd = tool "psd" [ unzip ] ''
    case "''${in,,}" in
      *.kra|*.ora) unzip -p "$in" mergedimage.png > "$t/img" 2>/dev/null || unzip -p "$in" Thumbnails/thumbnail.png > "$t/img" ;;
      *) magick "''${in}[0]" -background white -flatten "png:$t/img" ;;
    esac
    [ -s "$t/img" ] || exit 1
    ${fit}
  '';
  py = python3.withPackages (p: [ p.trimesh p.numpy p.pillow ]);
  model = tool "model" [ py ] ''
    python3 ${./model.py} "$in" "$out" "$size"
  '';
  fb2 = tool "fb2" [ python3 ] ''
    python3 ${./fb2.py} "$in" "$t/img"
    [ -s "$t/img" ] || exit 1
    ${fit}
  '';
  rawTypes = map (x: "image/" + x) [
    "x-canon-cr2" "x-canon-cr3" "x-canon-crw" "x-nikon-nef" "x-nikon-nrw" "x-sony-arw" "x-sony-sr2" "x-sony-srf"
    "x-fuji-raf" "x-olympus-orf" "x-panasonic-rw2" "x-panasonic-raw" "x-pentax-pef" "x-adobe-dng" "x-dng"
    "x-samsung-srw" "x-sigma-x3f" "x-minolta-mrw" "x-kodak-dcr" "x-kodak-kdc" "x-leica-rwl"
  ];
  audioTypes = map (x: "audio/" + x) [ "mpeg" "mp4" "x-m4a" "flac" "x-flac" "ogg" "x-vorbis+ogg" "opus" "x-opus+ogg" "aac" "x-wav" "wav" "x-aiff" "x-ms-wma" "x-ape" "x-wavpack" ];
  psdTypes = [ "image/vnd.adobe.photoshop" "image/x-psd" "application/x-photoshop" "image/x-xcf" "application/x-krita" "image/openraster" ];
  modelTypes = [ "model/stl" "application/sla" "model/x.stl-ascii" "model/x.stl-binary" "model/obj" "text/x-wavefront-obj" "application/x-tgif"
    "model/gltf+json" "model/gltf-binary" "application/x-ply" "model/ply" "application/vnd.off" "model/3mf" "application/vnd.ms-3mfdocument" ];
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
runCommand "theta-thumbnailers" { passthru = { inherit rawTypes psdTypes modelTypes; }; } ''
  mkdir -p $out/bin $out/share/thumbnailers
  ln -s ${office}/bin/* ${text}/bin/* ${audio}/bin/* ${raw}/bin/* ${psd}/bin/* ${model}/bin/* ${fb2}/bin/* $out/bin/
  cat > $out/share/thumbnailers/theta-office.thumbnailer <<'X'
  ${entry "${office}/bin/theta-office-thumbnailer" "%i %o %s" officeTypes}
  X
  cat > $out/share/thumbnailers/theta-text.thumbnailer <<'X'
  ${entry "${text}/bin/theta-text-thumbnailer" "%i %o %s" textTypes}
  X
  ${lib.concatMapStrings (x: ''
  cat > $out/share/thumbnailers/theta-${x.n}.thumbnailer <<'X'
  ${entry "${x.p}/bin/theta-${x.n}-thumbnailer" "%i %o %s" x.t}
  X
  '') [
    { n = "audio"; p = audio; t = audioTypes; }
    { n = "raw"; p = raw; t = rawTypes; }
    { n = "psd"; p = psd; t = psdTypes; }
    { n = "model"; p = model; t = modelTypes; }
    { n = "fb2"; p = fb2; t = [ "application/x-fictionbook+xml" "application/x-zip-compressed-fb2" ]; }
  ]}
  # woff2 のフォント（gnome-font-viewer の登録に入っていない）
  cat > $out/share/thumbnailers/theta-woff2.thumbnailer <<'X'
  [Thumbnailer Entry]
  TryExec=gnome-thumbnail-font
  Exec=gnome-thumbnail-font --size %s %u %o
  MimeType=font/woff2;application/font-woff2;
  X
  sed -i 's/^ *//' $out/share/thumbnailers/*.thumbnailer
''
