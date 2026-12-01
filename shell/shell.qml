//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io

// Theta OS のシェル。テーマの作り（style）ごとに、バーとデスクトップの部品を差し替える。
//   hud   … DARK・LIGHT（計器盤）
//   gazee … GAZEE（90 年代のデスクトップ）
//   agency… SECURED（紺のベルベットに金。機関の端末）
ShellRoot {
    Variants {
        model: Quickshell.screens
        delegate: Scope {
            id: perScreen
            required property ShellScreen modelData

            LazyLoader { active: Theme.style === "hud"; HudBar { screen: perScreen.modelData } }
            LazyLoader { active: Theme.style === "hud"; HudDesk { screen: perScreen.modelData } }
            LazyLoader { active: Theme.style === "gazee"; GazeeBar { screen: perScreen.modelData } }
            LazyLoader { active: Theme.style === "gazee"; GazeeDesk { screen: perScreen.modelData } }
            LazyLoader { active: Theme.style === "agency"; AgencyBar { screen: perScreen.modelData } }
            LazyLoader { active: Theme.style === "agency"; AgencyDesk { screen: perScreen.modelData } }
            LazyLoader { active: Theme.style === "agency" && Theme.t.wallpaper?.center === "live"; AgencyCore { screen: perScreen.modelData } }
        }
    }

    // theta-theme apply から呼ばれる: qs -p <このフォルダ> ipc call theta reload
    IpcHandler {
        target: "theta"
        function reload(): void { Theme.reload(); }
        function current(): string { return Theme.name; }
    }
}
