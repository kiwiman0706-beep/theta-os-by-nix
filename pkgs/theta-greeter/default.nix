# ログイン画面：cage（ログイン画面専用の小さな表示役）の中で Quickshell の greeter.qml を動かす。
# すぐ落ちたら（3D の描画が使えない VM など）ソフトウェア描画でもう一度、それも駄目なら
# 引数で渡された文字のログイン画面（tuigreet）に戻る。ログインできなくなることがないように。
{ writeShellApplication, cage, quickshell, coreutils, wlr-randr, theta-theme }:
writeShellApplication {
  name = "theta-greeter";
  runtimeInputs = [ cage quickshell coreutils wlr-randr ];
  excludeShellChecks = [ "SC2016" ]; # cage の中の sh で展開する文字列を、わざと単引用符で渡す
  text = ''
    shell=${theta-theme}/share/theta/shell/greeter.qml
    export THETA_SHELL_JSON=/var/lib/theta/greeter/shell.json
    export XKB_DEFAULT_LAYOUT=''${XKB_DEFAULT_LAYOUT:-jp}
    export QT_WAYLAND_DISABLE_WINDOWDECORATION=1   # 窓のタイトルバーを出さない

    # 8 秒より長く動いていたら、ちゃんと使われた（ログインした）とみなす
    lasted() {
      local start
      start=$(date +%s)
      "$@" || true
      [ $(( $(date +%s) - start )) -ge 8 ]
    }

    # 内蔵の画面を回す・拡大する機種（THETA_OUTPUTS・THETA_TRANSFORM・THETA_SCALE）は、cage の中で先に合わせる
    export shell
    run='for o in $(echo "''${THETA_OUTPUTS:-}" | tr , " "); do wlr-randr --output "$o" --transform "''${THETA_TRANSFORM:-normal}" --scale "''${THETA_SCALE:-1}" 2>/dev/null; done; exec qs -p "$shell"'
    if [ -z "''${THETA_OUTPUTS:-}" ]; then run='exec qs -p "$shell"'; fi
    [ "''${THETA_TRANSFORM:-}" = 0 ] && export THETA_TRANSFORM=normal

    if lasted cage -s -m last -- sh -c "$run"; then exit 0; fi
    if lasted env WLR_RENDERER=pixman QT_QUICK_BACKEND=software LIBGL_ALWAYS_SOFTWARE=1 \
         cage -s -m last -- sh -c "$run"; then exit 0; fi
    exec "$@"
  '';
}
