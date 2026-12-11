//@ pragma UseQApplication
//@ pragma IconTheme Papirus-Dark
import QtQuick
import Quickshell
import Quickshell.Io

// Theta OS のシェル。テーマの作り（style）ごとに、バーとデスクトップの部品を差し替える。
//   hud   … DARK・LIGHT（計器盤）
//   gazee … GAZEE（90 年代のデスクトップ）
//   agency… SECURED（紺のベルベットに金。機関の端末）
// 部品はファイル名で 1 つずつ読み込むので、どれか 1 つに誤りがあっても、ほかの部品は動き続ける。
ShellRoot {
    Variants {
        model: Quickshell.screens
        delegate: Scope {
            id: perScreen
            required property ShellScreen modelData

            component Part: LazyLoader {
                onItemChanged: if (item) item.screen = perScreen.modelData
            }

            Part { active: Theme.style === "hud"; source: "HudBar.qml" }
            Part { active: Theme.style === "hud"; source: "HudDesk.qml" }
            Part { active: Theme.style === "gazee"; source: "GazeeBar.qml" }
            Part { active: Theme.style === "gazee"; source: "GazeeDesk.qml" }
            Part { active: Theme.style === "agency"; source: "AgencyBar.qml" }
            Part { active: Theme.style === "agency"; source: "AgencyDock.qml" }
            Part { active: Theme.style === "agency"; source: "AgencyToasts.qml" }
            Part { active: Theme.style === "agency"; source: "AgencyRailLeft.qml" }
            Part { active: Theme.style === "agency"; source: "AgencyRailRight.qml" }
            // デスクトップに落としたファイルの受け口（いちばん下の層。紋章・地図の下）
            Part { active: Theme.style === "agency"; source: "AgencyDrop.qml" }
            Part { active: Theme.style === "agency" && Theme.t.core !== undefined && Theme.t.core.mode !== "map"; source: "AgencyCore.qml" }
            Part { active: Theme.style === "agency" && Theme.t.core !== undefined && Theme.t.core.mode === "map"; source: "AgencyMap.qml" }
            Part { active: Theme.style === "agency"; source: "AgencyIntro.qml" }
            // ミッションコントロール（どのテーマでも）
            Part { active: true; source: "Overview.qml" }
            Part { active: Ui.open === "keys"; source: "KeysHelp.qml" }
            // 無線 LAN を一覧から選んでつなぐ（どのテーマでも）
            Part { active: Ui.open === "wifi"; source: "WifiPanel.qml" }
            // ステージマネージャの左の列（切っているときは出ない）
            Part { active: Stage.on; source: "StageStrip.qml" }
        }
    }

    // 浮いた窓がバーの下に開いたら、内側へずらす（Hyprland）
    LazyLoader { active: true; source: "KeepInside.qml" }

    // 通知（SECURED だけシェルが受け取る。ほかは mako）
    LazyLoader { active: Theme.style === "agency"; source: "AgencyNotifs.qml" }

    // theta-theme apply から呼ばれる: qs -p <このフォルダ> ipc call theta reload
    IpcHandler {
        target: "theta"
        function reload(): void { Theme.reload(); }
        function current(): string { return Theme.name; }
        // Super+Space（theta-theme search）：上のバーの検索を開く。検索のないテーマでは false を返す
        // 左右のタブを開く・閉じる（id は tabs.json の id）。キーの割り当てや試しに使う
        function tab(id: string): void { Ui.toggle("tab:" + id, null); Ui.pinned = Ui.open !== ""; }
        // 下のバーの START（全アプリ）・通知の一覧
        // 無線 LAN の一覧（theta-theme wifi）
        function wifi(): void { Ui.toggle("wifi", null); }
        function start(): bool { if (Theme.style !== "agency") return false; Ui.toggle("start", null); return true; }
        // Super+M：START を開いて声を聞く
        function voice(): bool {
            if (Theme.style !== "agency") return false;
            if (Ui.open !== "start") Ui.toggle("start", null);
            Voice.start();
            return true;
        }
        // Super+/・下のバーの 󰌌：キーの一覧
        function keys(): void { Ui.toggle("keys", null); }
        function notes(): bool { if (Theme.style !== "agency") return false; Ui.toggle("notes", null); return true; }
        // Super+Tab・3 本指で上・ドックの DESK：ミッションコントロール（窓を並べて見せる）
        function overview(): void { Ui.toggle("overview", null); }
        // Super+S：ステージマネージャの入・切。状態を返す（true＝入）
        function stage(): bool { const was = Stage.on; Stage.toggle(); return !was; }
        // Super+B：上下左右のバーを隠す・戻す。状態を返す（true＝出ている）
        function bars(): bool { Ui.toggleBars(); return !Ui.barsHidden; }
        function search(): bool {
            if (Theme.style !== "agency") return false;
            Ui.toggle("search", null);
            return true;
        }
    }
}
