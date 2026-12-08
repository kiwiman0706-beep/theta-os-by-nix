# 紋章（assets/seal/secured.png）を、端末に出せる色つきの文字の絵（ANSI）にしたもの。chafa で作る
#   share/theta/seal/fastfetch.ans … fastfetch のロゴ（30 桁。kitty・Ghostty 以外の端末で使う）
#   share/theta/seal/motd.ans      … SSH でログインしたときに出す（40 桁）
#   share/theta/seal/tty.ans       … 文字の画面（TTY）用。16 色と █ だけ（netinstall の最初の画面と同じ）
{ runCommand, chafa }:
let
  seal = ../../assets/seal/secured.png;
  # 1 マス = 2×2 の点（quad）で細かく。色は 24bit。カーソルを隠すなどの余計な制御文字は出さない
  draw = width: "chafa -f symbols --colors full --symbols quad+half+block --polite on --animate off --size ${toString width}x ${seal}";
in
runCommand "theta-seal-ans" { nativeBuildInputs = [ chafa ]; } ''
  d=$out/share/theta/seal
  mkdir -p $d
  # 行の終わりで色を戻す（次の行や、横に並ぶ文字に色が移らないように）
  ${draw 30} | sed 's/$/\x1b[0m/' > $d/fastfetch.ans
  ${draw 40} | sed 's/$/\x1b[0m/' > $d/motd.ans
  cp ${../../netinstall/seal.ans} $d/tty.ans
''
