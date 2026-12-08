# ログイン画面：cage（ログイン画面専用の小さな表示役）の中で Quickshell の greeter.qml を動かす。
# すぐ落ちたら（3D の描画が使えない VM など）ソフトウェア描画でもう一度、それも駄目なら
# 引数で渡された文字のログイン画面（tuigreet）に戻る。ログインできなくなることがないように。
{ writeShellApplication, writeShellScript, runCommand, python3, cage, quickshell, coreutils, wlr-randr, theta-theme, theta-fonts, dejavu_fonts }:
let
  # 入れたばかりで、まだ一度もログインしていないとき（theta-theme が /var/lib/theta/greeter に置く前）に使う、
  # いつものテーマ（SECURED）のログイン画面の絵と設定。無いと、紋章のない素のログイン画面になってしまう
  firstBoot = runCommand "theta-greeter-first-boot" {
    nativeBuildInputs = [ (python3.withPackages (ps: [ ps.pillow ])) ];
    THETA_THEMES_DIR = "${theta-theme}/share/theta/themes";
    THETA_SHELL_DIR = "${theta-theme}/share/theta/shell";
    THETA_ASSETS_DIR = "${theta-theme}/share/theta/assets";
    THETA_FONTS_DIR = "${theta-fonts}/share/fonts/truetype";
    THETA_GLYPH_DIR = "${dejavu_fonts}/share/fonts/truetype";
  } ''
    export HOME=$TMPDIR
    mkdir -p $out
    python3 -I - <<EOF
    import json, sys
    from pathlib import Path
    sys.path.insert(0, "${theta-theme}/lib/theta")
    import theta_theme as T
    t = T.with_opacity(T.load_themes()[T.DEFAULT_THEME])
    out = Path("$out")
    T.render(t, out, (1920, 1080))
    data = dict(t, render=str(out), wallpaper_path=str(out / "wallpaper.png"))
    (out / "shell.json").write_text(json.dumps(data, ensure_ascii=False), encoding="utf-8")
    EOF
  '';

  # ログインした後のセッション（Hyprland など）を起こす役。greeter.qml が THETA_SESSION で受け取って使う。
  # 文字の画面を紺一色にしてカーソルを隠し、セッションの起動の文字（Hyprland のロゴや DEBUG の行）を画面に出さない
  session = writeShellScript "theta-session" ''
    printf '\033[0m\033[2J\033[3J\033[H\033[?25l' 2>/dev/null || true
    sleep 0.5
    exec /bin/sh -c "exec $*" </dev/null >/dev/null 2>&1
  '';
in
writeShellApplication {
  name = "theta-greeter";
  runtimeInputs = [ cage quickshell coreutils wlr-randr ];
  excludeShellChecks = [ "SC2016" ]; # cage の中の sh で展開する文字列を、わざと単引用符で渡す
  text = ''
    # 文字の画面を紺一色にしてカーソルを隠す（起動の画面からの切り替えの一瞬に、起動の文字が見えないように）
    printf '\033[0m\033[2J\033[3J\033[H\033[?25l' 2>/dev/null || true
    export THETA_SESSION=${session}
    # cage・Quickshell の起動の文字は画面（文字の画面）ではなくファイルへ
    log=/tmp/theta-greeter.log
    : > "$log" 2>/dev/null || log=/dev/null
    shell=${theta-theme}/share/theta/shell/greeter.qml
    export THETA_SHELL_JSON=/var/lib/theta/greeter/shell.json
    # まだ一度もログインしていない（テーマが置かれていない）ときは、いつものテーマで
    [ -s "$THETA_SHELL_JSON" ] || export THETA_SHELL_JSON=${firstBoot}/shell.json
    export XKB_DEFAULT_LAYOUT=''${XKB_DEFAULT_LAYOUT:-jp}
    export QT_WAYLAND_DISABLE_WINDOWDECORATION=1   # 窓のタイトルバーを出さない

    # ログインできた（greeter.qml がセッションを起動した）なら、その印のファイルがある。
    # 印が無くても 8 秒より長く動いていたら、ちゃんと使われたとみなす。
    # （前は時間だけで見ていたので、8 秒以内に素早くログインすると「起動に失敗した」と思って文字のログイン画面を出していた）
    mark=$(mktemp -u /tmp/theta-greeter-ok.XXXXXX)
    export THETA_GREETER_MARK=$mark
    lasted() {
      local start
      start=$(date +%s)
      rm -f "$mark"
      "$@" || true
      sleep 0.3
      if [ -e "$mark" ]; then rm -f "$mark"; return 0; fi
      [ $(( $(date +%s) - start )) -ge 8 ]
    }

    # 内蔵の画面を回す・拡大する機種（THETA_OUTPUTS・THETA_TRANSFORM・THETA_SCALE）は、cage の中で先に合わせる
    export shell
    run='for o in $(echo "''${THETA_OUTPUTS:-}" | tr , " "); do wlr-randr --output "$o" --transform "''${THETA_TRANSFORM:-normal}" --scale "''${THETA_SCALE:-1}" 2>/dev/null; done; exec qs -p "$shell"'
    if [ -z "''${THETA_OUTPUTS:-}" ]; then run='exec qs -p "$shell"'; fi
    [ "''${THETA_TRANSFORM:-}" = 0 ] && export THETA_TRANSFORM=normal

    # VM（THETA_GREETER_SOFTWARE=1）は 3D の描画で落ちやすいので、初めからソフトウェア描画で（1 回目の失敗の待ちと画面のちらつきを省く）
    if [ -z "''${THETA_GREETER_SOFTWARE:-}" ]; then
      if lasted cage -s -m last -- sh -c "$run" >>"$log" 2>&1; then exit 0; fi
    fi
    if lasted env WLR_RENDERER=pixman QT_QUICK_BACKEND=software LIBGL_ALWAYS_SOFTWARE=1 \
         cage -s -m last -- sh -c "$run" >>"$log" 2>&1; then exit 0; fi
    # どちらも駄目なら文字のログイン画面。画面の文字を消し、カーソルを戻してから
    printf '\033[2J\033[H\033[?25h' 2>/dev/null || true
    exec "$@"
  '';
}
