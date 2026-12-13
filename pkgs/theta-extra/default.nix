# 追加パック（USB に持ち歩くソフト）を作る・入れる道具。netinstall が入れるときにも同じ形を読む
{ writeShellApplication, gnutar, zstd, coreutils, util-linux, desktop-file-utils }:
writeShellApplication {
  name = "theta-extra";
  runtimeInputs = [ gnutar zstd coreutils util-linux desktop-file-utils ];
  text = builtins.readFile ./theta-extra.sh;
}
