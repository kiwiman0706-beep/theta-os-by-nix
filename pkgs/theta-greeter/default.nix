# ログイン画面：cage（ログイン画面専用の小さな表示役）の中で Quickshell の greeter.qml を動かす。
# すぐ落ちたら（3D の描画が使えない VM など）ソフトウェア描画でもう一度、それも駄目なら
# 引数で渡された文字のログイン画面（tuigreet）に戻る。ログインできなくなることがないように。
{ writeShellApplication, cage, quickshell, coreutils, theta-theme }:
writeShellApplication {
  name = "theta-greeter";
  runtimeInputs = [ cage quickshell coreutils ];
  text = ''
    shell=${theta-theme}/share/theta/shell/greeter.qml
    export THETA_SHELL_JSON=/var/lib/theta/greeter/shell.json
    export XKB_DEFAULT_LAYOUT=jp
    export QT_WAYLAND_DISABLE_WINDOWDECORATION=1   # 窓のタイトルバーを出さない

    # 8 秒より長く動いていたら、ちゃんと使われた（ログインした）とみなす
    lasted() {
      local start
      start=$(date +%s)
      "$@" || true
      [ $(( $(date +%s) - start )) -ge 8 ]
    }

    if lasted cage -s -m last -- qs -p "$shell"; then exit 0; fi
    if lasted env WLR_RENDERER=pixman QT_QUICK_BACKEND=software LIBGL_ALWAYS_SOFTWARE=1 \
         cage -s -m last -- qs -p "$shell"; then exit 0; fi
    exec "$@"
  '';
}
