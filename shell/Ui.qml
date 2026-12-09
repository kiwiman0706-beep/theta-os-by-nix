pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// SECURED のバーから開く板（検索・システムメニュー・状態の詳細）の開け閉めと、共通の寸法・操作。
// 一度に開くのは 1 つだけ。どの画面で開いたかも覚えて、その画面にだけ出す。
Singleton {
    id: ui
    property string open: ""      // "search" | "menu" | "status" | ""
    property string screenName: ""
    // 左右のタブのドロワーをピン留めしているか（離れても閉じない）。開くものが変わると外れる
    property bool pinned: false
    onOpenChanged: pinned = false

    // 上のバー中央の出っ張り（検索）の寸法。バーと検索の板で同じ形を描くので、ここで揃える
    // 狭い画面（論理の幅が 1600 未満。GPD Pocket など）では、出っ張りを細くし、バーの表示を詰める
    property bool narrow: false
    // 上下左右のバーを一時的に隠す（Super+B・START のシステム → HIDE BARS）。隠すとバーの分の余白もなくなり、窓が画面いっぱいに広がる
    property bool barsHidden: false
    function toggleBars() { close(); barsHidden = !barsHidden; }
    readonly property int tabW: narrow ? 400 : 520
    readonly property int slope: 26
    readonly property int band: 46
    readonly property int tabH: 56

    // ほかの窓に移ったら（押した・Alt+Tab など）、開いている板を閉じる。各側の HyprlandFocusGrab の控え
    // （板を開いた時の「窓なし」の知らせは数えない）
    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            if (ev.name !== "activewindowv2") return;
            const d = (ev.data ?? "").replace(/,/g, "").trim();
            if (d !== "" && ["start", "search", "menu", "status", "notes"].includes(ui.open)) ui.close();
        }
    }

    function toggle(name, screen) {
        if (open === name) { open = ""; return; }
        screenName = screen ? screen.name : (Hyprland.focusedMonitor?.name ?? "");
        open = name;
    }
    function close() { open = ""; }
    function isOpen(name, screen) {
        return open === name && (screenName === "" || !screen || screen.name === screenName);
    }

    // 電源・セッションなどの操作。システムメニューと検索の両方で使う（keys は検索用の言い換え）
    readonly property var actions: [
        { id: "lock",     en: "LOCK SCREEN",   glyph: "󰌾", keys: "lock ロック 画面ロック",            cmd: ["loginctl", "lock-session"] },
        { id: "logout",   en: "LOG OUT",       glyph: "󰍃", keys: "logout sign out exit ログアウト",    cmd: ["hyprctl", "dispatch", "exit"] },
        { id: "reboot",   en: "RESTART",       glyph: "󰜉", keys: "restart reboot 再起動",             cmd: ["systemctl", "reboot"] },
        { id: "poweroff", en: "SHUT DOWN",     glyph: "󰐥", keys: "shutdown power off 電源 シャットダウン", cmd: ["systemctl", "poweroff"] },
        { id: "theme",    en: "CHANGE THEME",  glyph: "󰏘", keys: "theme テーマ 見た目",                cmd: ["theta-theme", "menu"] },
        { id: "windowbar", en: "WINDOW TITLE BARS", glyph: "󰖲", keys: "title bar タイトルバー 窓 閉じる × ボタン 帯", cmd: ["theta-theme", "windowbar", "toggle"] },
        { id: "opacity",  en: "TRANSPARENCY",  glyph: "󰂵", keys: "transparency opacity glass blur 透け 透明 半透明 すりガラス", cmd: ["theta-theme", "opacity", "menu"] },
        { id: "live",     en: "LIVE WALLPAPER", glyph: "󰸉", keys: "live wallpaper animation 動く壁紙 アニメ 音 グラフ cava", cmd: ["theta-theme", "live", "toggle"] },
        { id: "bars",     en: "HIDE BARS",     glyph: "󰘕", keys: "hide bars bar 隠す バー 全画面 タイトルバー 掴めない Super+B", cmd: ["theta-theme", "bars"] },
        { id: "stage",    en: "STAGE MANAGER", glyph: "󰕮", keys: "stage manager ステージマネージャ 窓 整理 一つ", cmd: ["theta-theme", "stage"] },
        { id: "monitor",  en: "SYSTEM MONITOR", glyph: "󰍛", keys: "monitor btop process タスク プロセス", cmd: ["kitty", "-e", "btop"] },
        { id: "sound",    en: "SOUND SETTINGS", glyph: "󰕾", keys: "sound audio volume 音量 サウンド",   cmd: ["pwvucontrol"] },
        { id: "network",  en: "NETWORK SETTINGS", glyph: "󰛳", keys: "network wifi ネットワーク 無線",   cmd: ["nm-connection-editor"] }
    ]
    function run(cmd) { close(); Quickshell.execDetached(cmd); }
}
