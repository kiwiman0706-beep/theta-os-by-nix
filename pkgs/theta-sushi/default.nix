# Sushi（Nautilus で Space を押したときのプレビュー）に、EPUB の本文を見せる力を足したもの
#   EPUB を epub2html.py で 1 枚の HTML にして、Sushi の Web の画面（WebKit）で見せる。縦書きの本は縦書きのまま
{ sushi, python3, writeShellScript }:
let
  conv = writeShellScript "theta-epub2html" ''exec ${python3}/bin/python3 ${./epub2html.py} "$@"'';
in
sushi.overrideAttrs (o: {
  patches = (o.patches or [ ]) ++ [ ./epub.patch ];
  postPatch = (o.postPatch or "") + ''
    substituteInPlace src/viewers/html.js --replace-fail @epub2html@ ${conv}
  '';
})
