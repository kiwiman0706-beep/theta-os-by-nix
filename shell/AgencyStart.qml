import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets

// 下のバー左の START：アプリの一覧。左の列でジャンル（Genres.qml）を切り替え、打つとその場で絞り込み、
// Enter で選んでいるものを起動（↑↓・PageUp/Down で選ぶ）、Esc で閉じる。一覧は表の形で、行ごとに縞。右クリックでジャンル・ピン留め・アイコンの描き直し。
// 「SORT」で仕分け（HomeHatch の仕分けガイドと同じ：まだのアプリを 1 つずつ、ジャンルのボタンで振り分ける）。
// START を長押し・Super+M で声で起動（Voice.qml）。
PanelWindow {
    id: win
    property string screenName: ""
    property var dock: null
    readonly property bool shown: Ui.open === "start" && (Ui.screenName === "" || Ui.screenName === screenName)
    visible: shown || fade.running
    anchors { bottom: true; left: true }
    margins { bottom: 6; left: 10 }
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    implicitWidth: Ui.narrow ? 640 : 820
    implicitHeight: Math.min(660, (screen?.height ?? 900) - 130)
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "theta-start"
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None   // 開いたらキーはここへ。ほかの窓を押せばそちらへ移り、閉じる（Exclusive だと移れない）
    mask: Region { item: body }

    property int sel: 0
    property string genre: ""            // "" ＝すべて、"?" ＝未分類
    property bool sorting: false
    property var menuFor: null           // 右クリックしたアプリ
    onShownChanged: {
        if (shown) { input.text = ""; sel = 0; sorting = false; menuFor = null; input.forceActiveFocus(); list.positionViewAtBeginning(); }
        else Voice.candidates = [];
    }

    readonly property var base: {
        Genres.apps;
        return genre === "" ? Genres.all : genre === "?" ? Genres.unsorted : Genres.of(genre);
    }
    readonly property var shownApps: {
        const q = input.text.trim().toLowerCase();
        if (q === "" && Voice.candidates.length) return Voice.candidates;   // 声で決まらなかったときの候補
        const list = q === "" ? base : Genres.all;   // 打ったら全部から探す
        if (q === "") return list;
        const r = Voice.readings;
        return list.filter(e => [e.name, e.genericName, e.comment, e.id, (e.keywords || []).join(" "), (r[e.id] || []).join(" ")]
            .some(s => (s || "").toLowerCase().includes(q)));
    }
    function launch(e) { Ui.close(); e.execute(); }

    component Btn: MouseArea {
        id: b
        property string label
        property bool on: false
        width: bt.implicitWidth + 18; height: 26
        hoverEnabled: true
        Rectangle { anchors.fill: parent; color: b.on ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.3) : b.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14) : "transparent"; border { width: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.5) } }
        Text { id: bt; anchors.centerIn: parent; text: b.label; color: Theme.fg; font { family: Theme.ui; pixelSize: 12 } }
    }

    Item {
        id: body
        anchors.fill: parent
        opacity: win.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { id: fade; duration: 140 } }
        // 開くとき：下（ドック）を軸に、少し奥へ倒れた所から起き上がって出てくる
        property real rise: win.shown ? 1 : 0
        Behavior on rise { NumberAnimation { duration: win.shown ? 260 : 150; easing.type: win.shown ? Easing.OutBack : Easing.InCubic; easing.overshoot: 1.1 } }
        transform: [
            Rotation { origin.x: body.width / 2; origin.y: body.height; axis { x: 1; y: 0; z: 0 } angle: (1 - body.rise) * 16 },
            Scale { origin.x: body.width / 2; origin.y: body.height; xScale: 0.94 + 0.06 * body.rise; yScale: 0.94 + 0.06 * body.rise },
            Translate { y: (1 - body.rise) * 24 }
        ]

        Chamfer {
            anchors.fill: parent; cut: 14; double: true
            tl: false; br: false; tr: true; bl: true
            fill: Theme.glass
        }

        // ── 見出し
        Row {
            id: head
            x: 18; y: 16
            spacing: 12
            Text { text: "󰀻"; color: Theme.accent; font { family: "JetBrainsMono Nerd Font"; pixelSize: 20 } anchors.verticalCenter: parent.verticalCenter }
            Text { text: win.sorting ? "SORT APPS" : "START"; color: Theme.accent; font { family: Theme.display; pixelSize: 20; letterSpacing: 3 } anchors.verticalCenter: parent.verticalCenter }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: win.sorting ? Genres.unsorted.length + " LEFT" : win.shownApps.length + " APPS"
                color: Theme.faint; font { family: Theme.mono; pixelSize: 11; letterSpacing: 2 }
            }
            // 声：聞いている間と結果
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: Voice.state !== ""
                text: "󰍬 " + Voice.status
                color: Voice.state === "listening" ? Theme.accent : Theme.muted
                font { family: Theme.ui; pixelSize: 12 }
            }
        }
        Rectangle {
            id: box
            visible: !win.sorting
            anchors { right: parent.right; rightMargin: 18; verticalCenter: head.verticalCenter }
            width: 240; height: 30
            color: Qt.rgba(1, 1, 1, 0.05)
            border { width: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, input.activeFocus ? 0.8 : 0.4) }
            TextInput {
                id: input
                anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.fg
                font { family: Theme.ui; pixelSize: 14 }
                clip: true
                onTextChanged: win.sel = 0
                Keys.onEscapePressed: { if (win.menuFor) win.menuFor = null; else Ui.close(); }
                Keys.onReturnPressed: if (win.shownApps[win.sel]) win.launch(win.shownApps[win.sel])
                Keys.onEnterPressed: if (win.shownApps[win.sel]) win.launch(win.shownApps[win.sel])
                Keys.onDownPressed: win.sel = Math.min(win.sel + 1, win.shownApps.length - 1)
                Keys.onUpPressed: win.sel = Math.max(win.sel - 1, 0)
                Keys.onPressed: e => {
                    if (e.key === Qt.Key_PageDown) { win.sel = Math.min(win.sel + 10, win.shownApps.length - 1); e.accepted = true; }
                    else if (e.key === Qt.Key_PageUp) { win.sel = Math.max(win.sel - 10, 0); e.accepted = true; }
                }
                Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: input.text === ""; text: "TYPE TO FILTER"; color: Theme.faint; font { family: Theme.mono; pixelSize: 12; letterSpacing: 2 } }
            }
        }
        Rectangle { x: 18; y: 58; width: parent.width - 36; height: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.3) }

        // ── 左：ジャンルの列
        ListView {
            id: side
            visible: !win.sorting
            x: 12; y: 66
            width: 150; height: parent.height - 66 - 52
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: [""].concat(Genres.genres).concat(["?"])
            delegate: MouseArea {
                id: gi
                required property string modelData
                readonly property bool cur: win.genre === modelData
                readonly property int n: { Genres.apps; return modelData === "" ? Genres.all.length : modelData === "?" ? Genres.unsorted.length : Genres.count(modelData); }
                visible: modelData === "" || n > 0 || modelData === "?"
                width: side.width; height: visible ? 30 : 0
                hoverEnabled: true
                onClicked: { win.genre = modelData; win.sel = 0; input.text = ""; input.forceActiveFocus(); }
                Rectangle { anchors.fill: parent; color: gi.cur ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.2) : gi.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : "transparent" }
                Rectangle { visible: gi.cur; width: 3; height: parent.height; color: Theme.accent }
                Text { x: 10; anchors.verticalCenter: parent.verticalCenter; text: gi.modelData === "" ? "󰀻" : gi.modelData === "?" ? "󰘥" : Genres.glyph(gi.modelData); color: Theme.accent; font { family: "JetBrainsMono Nerd Font"; pixelSize: 13 } }
                Text {
                    x: 32; width: parent.width - 64
                    anchors.verticalCenter: parent.verticalCenter
                    text: gi.modelData === "" ? "すべて" : gi.modelData === "?" ? "未分類" : gi.modelData
                    color: gi.cur ? Theme.fg : Theme.muted
                    elide: Text.ElideRight
                    font { family: Theme.ui; pixelSize: 12 }
                }
                Text { anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } text: gi.n; color: Theme.faint; font { family: Theme.mono; pixelSize: 10 } }
            }
        }
        Btn {
            visible: !win.sorting
            x: 12; anchors { bottom: parent.bottom; bottomMargin: 16 }
            width: 150
            label: Genres.unsorted.length > 0 ? "󰒺  仕分ける（" + Genres.unsorted.length + "）" : "󰒺  仕分けなおす"
            onClicked: { win.sorting = true; sorter.i = 0; }
        }

        // ── アプリの一覧（表の形。奇数行と偶数行で地の色を変える）
        Item {
            id: table
            visible: !win.sorting
            x: side.x + side.width + 8; y: 66
            width: parent.width - x - 14; height: parent.height - 80
            readonly property real colNo: 34
            readonly property real colIcon: 34
            readonly property real colName: Math.min(220, width * 0.36)
            readonly property real colGenre: Ui.narrow ? 0 : 96
            readonly property color stripe: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.09)

            // 見出しの行
            Item {
                id: thead
                width: parent.width; height: 24
                Rectangle { anchors.fill: parent; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16) }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.accent }
                component Th: Text { color: Theme.accent; font { family: Theme.mono; pixelSize: 10; letterSpacing: 2 } anchors.verticalCenter: parent.verticalCenter }
                Th { x: 8; text: "NO." }
                Th { x: table.colNo + table.colIcon + 4; text: "APPLICATION" }
                Th { x: table.colNo + table.colIcon + table.colName + 12; text: "DESCRIPTION" }
                Th { visible: table.colGenre > 0; anchors.right: parent.right; anchors.rightMargin: 10; text: "GENRE" }
            }

            ListView {
                id: list
                anchors { top: thead.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: win.shownApps
                currentIndex: win.sel
                onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
                delegate: MouseArea {
                    id: row
                    required property var modelData
                    required property int index
                    width: list.width; height: 40
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: m => { if (m.button === Qt.RightButton) win.menuFor = modelData; else win.launch(modelData); }
                    onContainsMouseChanged: if (containsMouse) win.sel = index
                    readonly property bool cur: index === win.sel
                    readonly property string genre: { Genres.apps; return Genres.apps[modelData.id] ?? ""; }

                    // 縞：奇数行に薄い金の地
                    Rectangle { anchors.fill: parent; color: row.index % 2 === 1 ? table.stripe : "transparent" }
                    // 選んでいる行：金の地・左に金の帯・上下に細線
                    Rectangle {
                        anchors.fill: parent; visible: row.cur
                        color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.2)
                        border { width: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.7) }
                    }
                    Rectangle { visible: row.cur; width: 3; height: parent.height; color: Theme.accent }

                    Text {
                        x: 8; anchors.verticalCenter: parent.verticalCenter
                        text: ("00" + (row.index + 1)).slice(-2)
                        color: row.cur ? Theme.accent : Theme.faint
                        font { family: Theme.mono; pixelSize: 11 }
                    }
                    IconImage {
                        x: table.colNo; anchors.verticalCenter: parent.verticalCenter
                        implicitSize: 24
                        source: Quickshell.iconPath(row.modelData.icon, "application-x-executable")
                    }
                    Text {
                        x: table.colNo + table.colIcon + 4; width: table.colName
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.name
                        color: row.cur ? Theme.fg : Qt.lighter(Theme.muted, 1.15)
                        elide: Text.ElideRight
                        font { family: Theme.ui; pixelSize: 13; weight: row.cur ? Font.DemiBold : Font.Normal }
                    }
                    Text {
                        x: table.colNo + table.colIcon + table.colName + 12
                        width: parent.width - x - table.colGenre - 26
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.genericName || row.modelData.comment || ""
                        color: Theme.faint
                        elide: Text.ElideRight
                        font { family: Theme.ui; pixelSize: 11 }
                    }
                    Text {
                        visible: table.colGenre > 0
                        anchors { right: parent.right; rightMargin: 26; verticalCenter: parent.verticalCenter }
                        width: table.colGenre - 10; horizontalAlignment: Text.AlignRight
                        text: row.genre !== "" ? row.genre : "—"
                        color: row.genre !== "" ? Theme.muted : Theme.faint
                        elide: Text.ElideRight
                        font { family: Theme.ui; pixelSize: 10 }
                    }
                    Text {
                        visible: win.dock && win.dock.pins.includes(row.modelData.id)
                        anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        text: "󰐃"; color: Theme.accent
                        font { family: "JetBrainsMono Nerd Font"; pixelSize: 11 }
                    }
                }
                // 下に続きがあるとき、うすく消える
                Rectangle {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                    height: 24; visible: !list.atYEnd
                    gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.45) } }
                }
            }
            Text {
                anchors.centerIn: parent; visible: win.shownApps.length === 0
                text: "見つかりません"; color: Theme.faint; font { family: Theme.ui; pixelSize: 13 }
            }
        }

        // ── 仕分け（1 つずつ）
        Item {
            id: sorter
            visible: win.sorting
            property int i: 0
            readonly property var list: Genres.unsorted.length > 0 ? Genres.unsorted : Genres.all
            readonly property var app: list[Math.min(i, list.length - 1)] ?? null
            readonly property string hint: app ? Genres.suggest(app) : ""
            x: 18; y: 70
            width: parent.width - 36; height: parent.height - 84

            Column {
                visible: sorter.app !== null
                width: parent.width
                spacing: 14
                Row {
                    spacing: 16
                    IconImage { implicitSize: 64; source: sorter.app ? Quickshell.iconPath(sorter.app.icon, "application-x-executable") : "" }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        Text { text: sorter.app?.name ?? ""; color: Theme.fg; font { family: Theme.ui; pixelSize: 20; weight: Font.DemiBold } }
                        Text { text: sorter.app?.genericName || sorter.app?.comment || ""; color: Theme.muted; font { family: Theme.ui; pixelSize: 12 } }
                        Text {
                            text: (Genres.apps[sorter.app?.id] ? "いま：" + Genres.apps[sorter.app.id] + "　" : "") + (sorter.hint ? "おすすめ：" + sorter.hint : "")
                            color: Theme.faint; font { family: Theme.ui; pixelSize: 11 }
                        }
                    }
                }
                Flow {
                    width: parent.width
                    spacing: 8
                    Repeater {
                        model: Genres.genres
                        delegate: Btn {
                            required property string modelData
                            height: 34
                            label: Genres.glyph(modelData) + "  " + modelData
                            on: modelData === sorter.hint || Genres.apps[sorter.app?.id] === modelData
                            onClicked: { Genres.set(sorter.app.id, modelData); if (Genres.unsorted.length === 0) sorter.i++; }
                        }
                    }
                }
                Row {
                    spacing: 8
                    Btn { label: "󰒭  あとで"; onClicked: sorter.i = (sorter.i + 1) % Math.max(1, sorter.list.length) }
                    Btn { label: "󰒮  ひとつ戻る"; visible: Genres.unsorted.length === 0 && sorter.i > 0; onClicked: sorter.i-- }
                    Btn { label: "󰄬  おわる"; onClicked: win.sorting = false }
                }
            }
            Text {
                anchors.centerIn: parent
                visible: sorter.app === null
                text: "仕分けるアプリがありません"
                color: Theme.faint; font { family: Theme.ui; pixelSize: 14 }
            }
        }

        // ── 右クリックのメニュー（アプリごと）
        MouseArea {
            anchors.fill: parent
            visible: win.menuFor !== null
            onClicked: win.menuFor = null
            Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, 0.35) }
            Item {
                anchors.centerIn: parent
                width: 420; height: mcol.implicitHeight + 28
                MouseArea { anchors.fill: parent }   // 中を押しても閉じない
                Chamfer { anchors.fill: parent; cut: 10; fill: Theme.glass; stroke: Theme.accent; strokeWidth: 1 }
                Column {
                    id: mcol
                    x: 14; y: 14
                    width: parent.width - 28
                    spacing: 10
                    Row {
                        spacing: 12
                        IconImage { implicitSize: 36; source: win.menuFor ? Quickshell.iconPath(win.menuFor.icon, "application-x-executable") : "" }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            Text { text: win.menuFor?.name ?? ""; color: Theme.fg; font { family: Theme.ui; pixelSize: 15; weight: Font.DemiBold } }
                            Text {
                                text: (Voice.readings[win.menuFor?.id] ?? []).length ? "呼び方：" + Voice.readings[win.menuFor.id].join("・") : "呼び方：まだ（声の準備で作ります）"
                                color: Theme.faint; font { family: Theme.ui; pixelSize: 11 }
                            }
                        }
                    }
                    Text { text: "ジャンル"; color: Theme.accent; font { family: Theme.mono; pixelSize: 11; letterSpacing: 2 } }
                    Flow {
                        width: parent.width
                        spacing: 6
                        Repeater {
                            model: Genres.genres.concat([""])
                            delegate: Btn {
                                required property string modelData
                                label: modelData === "" ? "未分類に戻す" : modelData
                                on: win.menuFor && (Genres.apps[win.menuFor.id] ?? "") === modelData
                                onClicked: { Genres.set(win.menuFor.id, modelData); win.menuFor = null; }
                            }
                        }
                    }
                    Row {
                        spacing: 6
                        Btn {
                            label: win.dock && win.menuFor && win.dock.pins.includes(win.menuFor.id) ? "󰐄  ドックから外す" : "󰐃  ドックに置く"
                            onClicked: { if (win.dock) win.dock.togglePin(win.menuFor.id); win.menuFor = null; }
                        }
                        Btn {
                            label: "󰏘  アイコンを描き直す"
                            onClicked: {
                                const id = win.menuFor.id.replace(/\.desktop$/, "");
                                Quickshell.execDetached(["theta-theme", "icons", "--force", "--notify", "--only", id, id + ".desktop"]);
                                win.menuFor = null;
                            }
                        }
                    }
                }
            }
        }
    }
}
