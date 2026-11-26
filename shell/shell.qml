//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io

// Theta OS のシェル。テーマの作り（style）ごとに、バーとデスクトップの部品を差し替える。
//   hud   … DARK・LIGHT（計器盤）
//   gazee … GAZEE（90 年代のデスクトップ）
ShellRoot {
    Variants {
        model: Quickshell.screens
        delegate: Scope {
            id: perScreen
            required property ShellScreen modelData

            LazyLoader { active: Theme.style !== "gazee"; HudBar { screen: perScreen.modelData } }
            LazyLoader { active: Theme.style !== "gazee"; HudDesk { screen: perScreen.modelData } }
            LazyLoader { active: Theme.style === "gazee"; GazeeBar { screen: perScreen.modelData } }
            LazyLoader { active: Theme.style === "gazee"; GazeeDesk { screen: perScreen.modelData } }
        }
    }

    // theta-theme apply から呼ばれる: qs -p <このフォルダ> ipc call theta reload
    IpcHandler {
        target: "theta"
        function reload(): void { Theme.reload(); }
        function current(): string { return Theme.name; }
    }
}
