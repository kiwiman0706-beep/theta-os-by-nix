import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// SECURED の中央：世界地図（太平洋中心）。
//   昼と夜（太陽高度から計算、薄明も段階的に）・太陽の真下の地点・日付変更線と両側の日付・0 時の線
//   都市の印と現地時刻（OS のタイムゾーンで計算するので夏時間も正しい）・自分の場所の日の出と日の入り
// 地図そのもの（陸地と海岸線）は theta-theme が map.png に書き出す。クリックは下へ通す。
PanelWindow {
    id: wm
    readonly property var cfg: Theme.t.core ?? ({})
    readonly property var proj: cfg.map ?? ({ center: 150, top: 82, bottom: -58 })
    readonly property real left: proj.center - 180
    readonly property real sh: screen ? screen.height : 1080
    readonly property real sw: screen ? screen.width : 1920
    readonly property real u: sh / 1080
    readonly property real pad: 18 * u
    // 使える高さ：上のバー（約 60px）の下から、左下の SYSTEM STATUS（約 300px）の上まで
    readonly property real availTop: 66
    readonly property real availBottom: sh - 340
    readonly property real chrome: pad * 2 + 26 * u + 60 * u + 20 * u
    readonly property real ratio: (proj.top - proj.bottom) / 360
    readonly property real mapW: Math.min(sw * 0.66, 1500 * u, (availBottom - availTop - chrome) / ratio)
    readonly property real mapH: mapW * ratio

    anchors { top: true; left: true }
    margins {
        left: Math.round((sw - implicitWidth) / 2)
        top: Math.round(availTop + Math.max(0, (availBottom - availTop - implicitHeight) / 2))
    }
    implicitWidth: Math.round(mapW + pad * 2)
    implicitHeight: Math.round(body.implicitHeight + pad * 2)
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "theta-map"
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}

    readonly property color gold: Theme.accent
    readonly property var days: ["日", "月", "火", "水", "木", "金", "土"]
    readonly property var daysEn: ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]

    // ── 自分の場所（~/.config/theta/location.json）
    property var home: ({ name: "東京", lat: 35.68, lon: 139.77 })
    FileView {
        path: Quickshell.env("HOME") + "/.config/theta/location.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { wm.home = JSON.parse(text()); } catch (e) {} }
    }

    // ── 都市（theme の core.cities）
    readonly property var cities: cfg.cities ?? [
        { name: "東京", en: "TOKYO", tz: "Asia/Tokyo", lat: 35.68, lon: 139.77 },
        { name: "ニューヨーク", en: "NEW YORK", tz: "America/New_York", lat: 40.71, lon: -74.01 },
        { name: "ロンドン", en: "LONDON", tz: "Europe/London", lat: 51.51, lon: -0.13 }
    ]
    // 現地時刻は OS に聞く（TZ=… date）。30 秒ごと
    property var cityTimes: ({})
    Process {
        id: tzProc
        command: ["sh", "-c", wm.cities.map(c => "printf '%s|' '" + c.tz + "'; TZ='" + c.tz + "' date '+%H:%M|%w|%z|%m/%d'").join("; ")]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = {};
                for (const l of text.trim().split("\n")) {
                    const p = l.split("|");
                    if (p.length >= 5) out[p[0]] = { time: p[1], wday: Number(p[2]), off: p[3], date: p[4] };
                }
                wm.cityTimes = out;
            }
        }
    }
    Timer { interval: 30000; running: true; repeat: true; triggeredOnStart: true; onTriggered: tzProc.running = true }
    Connections { target: Sys; function onNowChanged() { if (Sys.now.getSeconds() === 0) tzProc.running = true; } }

    // ── 太陽の位置（NOAA の近似式）
    readonly property var sun: {
        const d = Sys.now;
        const start = Date.UTC(d.getUTCFullYear(), 0, 1);
        const n = Math.floor((d.getTime() - start) / 86400000) + 1;
        const hrs = d.getUTCHours() + d.getUTCMinutes() / 60 + d.getUTCSeconds() / 3600;
        const g = 2 * Math.PI / 365 * (n - 1 + (hrs - 12) / 24);
        const decl = 0.006918 - 0.399912 * Math.cos(g) + 0.070257 * Math.sin(g) - 0.006758 * Math.cos(2 * g)
                   + 0.000907 * Math.sin(2 * g) - 0.002697 * Math.cos(3 * g) + 0.00148 * Math.sin(3 * g);
        const eqt = 229.18 * (0.000075 + 0.001868 * Math.cos(g) - 0.032077 * Math.sin(g)
                   - 0.014615 * Math.cos(2 * g) - 0.040849 * Math.sin(2 * g));
        let lon = -15 * (hrs - 12 + eqt / 60);
        lon = ((lon + 540) % 360) - 180;
        return { decl: decl, lon: lon, eqt: eqt, hrs: hrs };
    }

    function x(lon) { return ((lon - left) % 360 + 360) % 360 / 360 * mapW; }
    function y(lat) { return (proj.top - lat) / (proj.top - proj.bottom) * mapH; }

    // 自分の場所の日の出・日の入り（太陽の中心が -0.833 度）
    function sunTimes() {
        const rad = Math.PI / 180, lat = home.lat * rad, dec = sun.decl;
        const c = (Math.sin(-0.833 * rad) - Math.sin(lat) * Math.sin(dec)) / (Math.cos(lat) * Math.cos(dec));
        if (c > 1) return "極夜";
        if (c < -1) return "白夜";
        const h0 = Math.acos(c) / rad;
        const noonUtc = 12 - home.lon / 15 - sun.eqt / 60;
        const base = Date.UTC(Sys.now.getUTCFullYear(), Sys.now.getUTCMonth(), Sys.now.getUTCDate());
        // 自分の場所の時刻帯（home.tz、無ければ最初の都市）のずれで表す
        const tm = cityTimes[home.tz ?? cities[0].tz];
        const off = tm ? (tm.off[0] === "-" ? -1 : 1) * (Number(tm.off.slice(1, 3)) + Number(tm.off.slice(3, 5)) / 60) : 0;
        const fmt = h => { const dd = new Date(base + (h + off) * 3600000); return Sys.pad(dd.getUTCHours()) + ":" + Sys.pad(dd.getUTCMinutes()); };
        return "日の出 " + fmt(noonUtc - h0 / 15) + "  ·  日の入り " + fmt(noonUtc + h0 / 15);
    }

    // 日付変更線（実際の折れ曲がりの近似）
    readonly property var idl: [
        [180, 90], [180, 75], [-169, 68.3], [-169, 65.5], [170, 52.5], [180, 48], [180, 5],
        [-150, 5], [-150, -12], [-171, -13.5], [-172.5, -15], [-172.5, -45], [180, -51.5], [180, -90]
    ]

    Chamfer {
        anchors.fill: parent; cut: 16; double: true
        fill: Qt.rgba(0.02, 0.06, 0.16, 0.82)
    }

    Column {
        id: body
        x: wm.pad; y: wm.pad
        width: wm.mapW
        spacing: 10 * wm.u

        // 見出し
        Item {
            width: parent.width; height: 26 * wm.u
            Row {
                spacing: 10 * wm.u
                anchors.verticalCenter: parent.verticalCenter
                Text { text: "WORLD STATUS"; color: wm.gold; font { family: Theme.display; pixelSize: 22 * wm.u; letterSpacing: 2 } }
                Text { text: "世界の状況"; color: Theme.muted; font { family: Theme.ui; pixelSize: 13 * wm.u } anchors.verticalCenter: parent.verticalCenter }
            }
            Text {
                anchors.centerIn: parent
                text: wm.home.name + "  " + wm.sunTimes()
                color: Theme.fg
                font { family: Theme.ui; pixelSize: 13 * wm.u }
            }
            Text {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                text: "UTC " + Qt.formatDateTime(new Date(Sys.now.getTime() + Sys.now.getTimezoneOffset() * 60000), "MM/dd HH:mm:ss")
                color: wm.gold
                font { family: Theme.mono; pixelSize: 14 * wm.u }
            }
        }

        // 地図
        Item {
            id: map
            width: wm.mapW; height: wm.mapH
            clip: true

            Image {
                anchors.fill: parent
                source: Theme.t.render ? "file://" + Theme.t.render + "/map.png" : ""
                smooth: true
                cache: false
            }

            // 夜：小さな格子で太陽高度を計算して、なめらかに拡大
            Canvas {
                id: night
                width: 240; height: Math.round(240 * wm.ratio)
                smooth: true
                transform: Scale { xScale: wm.mapW / night.width; yScale: wm.mapH / night.height }
                property real stamp: Math.floor(Sys.now.getTime() / 60000)
                onStampChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    const rad = Math.PI / 180, dec = wm.sun.decl;
                    const sd = Math.sin(dec), cd = Math.cos(dec);
                    for (let j = 0; j < height; j++) {
                        const lat = (wm.proj.top - (j + 0.5) / height * (wm.proj.top - wm.proj.bottom)) * rad;
                        const sl = Math.sin(lat), cl = Math.cos(lat);
                        for (let i = 0; i < width; i++) {
                            const lon = wm.left + (i + 0.5) / width * 360;
                            const alt = Math.asin(sl * sd + cl * cd * Math.cos((lon - wm.sun.lon) * rad)) / rad;
                            // 0 度（日の入り）〜 -18 度（天文薄明の終わり）で暗くなる
                            const k = Math.max(0, Math.min(1, (0.5 - alt) / 18.5));
                            if (k <= 0) continue;
                            ctx.fillStyle = Qt.rgba(0.004, 0.016, 0.055, k * 0.8);
                            ctx.fillRect(i, j, 1, 1);
                        }
                    }
                }
                Component.onCompleted: requestPaint()
            }

            // 0 時の線（地方平均時で 0:00）
            Rectangle {
                readonly property real lon: ((-15 * wm.sun.hrs + 540) % 360) - 180
                x: wm.x(lon) - 0.5; y: 0; width: 1; height: parent.height
                color: Qt.rgba(1, 1, 1, 0.35)
                Text {
                    x: -width - 4 * wm.u; y: 24 * wm.u
                    text: "0:00"
                    color: Qt.rgba(1, 1, 1, 0.6)
                    font { family: Theme.mono; pixelSize: 11 * wm.u }
                }
            }

            // 日付変更線と両側の日付
            Canvas {
                id: idlCanvas
                anchors.fill: parent
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    ctx.strokeStyle = Qt.rgba(wm.gold.r, wm.gold.g, wm.gold.b, 0.9);
                    ctx.lineWidth = 1.5 * wm.u;
                    ctx.setLineDash([6, 4]);
                    ctx.beginPath();
                    wm.idl.forEach((p, i) => {
                        const px = wm.x(p[0] === 180 ? 179.999 : p[0]), py = wm.y(p[1]);
                        if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py);
                    });
                    ctx.stroke();
                }
                Component.onCompleted: requestPaint()
            }
            Row {
                readonly property var west: new Date(Sys.now.getTime() + (Sys.now.getTimezoneOffset() + 720) * 60000)
                readonly property var east: new Date(Sys.now.getTime() + (Sys.now.getTimezoneOffset() - 720) * 60000)
                x: wm.x(180) - westLabel.width - 8 * wm.u; y: 6 * wm.u
                spacing: 16 * wm.u
                Text {
                    id: westLabel
                    text: "◀ " + Qt.formatDateTime(parent.west, "MM/dd") + " " + wm.daysEn[parent.west.getDay()]
                    color: wm.gold; font { family: Theme.mono; pixelSize: 12 * wm.u }
                }
                Text {
                    text: Qt.formatDateTime(parent.east, "MM/dd") + " " + wm.daysEn[parent.east.getDay()] + " ▶"
                    color: Theme.muted; font { family: Theme.mono; pixelSize: 12 * wm.u }
                }
            }
            Text {
                x: wm.x(180) + 6 * wm.u; y: parent.height - height - 6 * wm.u
                text: "日付変更線"
                color: wm.gold; font { family: Theme.ui; pixelSize: 11 * wm.u }
            }

            // 太陽の真下の地点
            Item {
                x: wm.x(wm.sun.lon); y: wm.y(wm.sun.decl * 180 / Math.PI)
                Rectangle { x: -11 * wm.u; y: -11 * wm.u; width: 22 * wm.u; height: width; radius: width / 2
                    color: Qt.rgba(1, 0.85, 0.4, 0.18) }
                Rectangle { x: -5 * wm.u; y: -5 * wm.u; width: 10 * wm.u; height: width; radius: width / 2
                    color: "#FFD86B"; border { width: 1; color: "#3A2A0C" } }
            }

            // 都市
            Repeater {
                model: wm.cities
                delegate: Item {
                    required property var modelData
                    readonly property bool isHome: Math.abs(modelData.lat - wm.home.lat) < 0.5 && Math.abs(modelData.lon - wm.home.lon) < 0.5
                    readonly property var tm: wm.cityTimes[modelData.tz]
                    x: wm.x(modelData.lon); y: wm.y(modelData.lat)
                    Rectangle {
                        x: -width / 2; y: -height / 2
                        width: (isHome ? 10 : 7) * wm.u; height: width
                        rotation: isHome ? 45 : 0
                        radius: isHome ? 0 : width / 2
                        color: isHome ? Theme.highlight : wm.gold
                        border { width: 1; color: "#000000" }
                    }
                    Text {
                        x: (modelData.dx ?? 8) * wm.u
                        y: (modelData.dy ?? -8) * wm.u - height / 2
                        text: modelData.en + "  " + (tm ? tm.time : "--:--")
                        color: isHome ? Theme.highlight : Theme.fg
                        style: Text.Outline; styleColor: "#000814"
                        font { family: Theme.mono; pixelSize: 12 * wm.u }
                    }
                }
            }
        }

        // 都市の時計の列
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 10 * wm.u
            Repeater {
                model: wm.cities
                delegate: Item {
                    required property var modelData
                    readonly property var tm: wm.cityTimes[modelData.tz]
                    readonly property var homeTm: wm.cityTimes[wm.cities[0].tz]
                    // 自分の場所（最初の都市）との時差
                    function hours(off) { if (!off) return 0; const s = off[0] === "-" ? -1 : 1; return s * (Number(off.slice(1, 3)) + Number(off.slice(3, 5)) / 60); }
                    readonly property real diff: tm && homeTm ? hours(tm.off) - hours(homeTm.off) : 0
                    width: (wm.mapW - 10 * wm.u * (wm.cities.length - 1)) / wm.cities.length
                    height: 60 * wm.u
                    Chamfer { anchors.fill: parent; cut: 8 * wm.u; strokeWidth: 1; stroke: Qt.rgba(wm.gold.r, wm.gold.g, wm.gold.b, 0.5) }
                    Column {
                        anchors.centerIn: parent
                        spacing: 1 * wm.u
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.name
                            color: Theme.muted; font { family: Theme.ui; pixelSize: 12 * wm.u }
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: tm ? tm.time : "--:--"
                            color: Theme.fg; font { family: Theme.display; pixelSize: 24 * wm.u; letterSpacing: 1 }
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: tm ? tm.date + " " + wm.days[tm.wday] + "   " + (diff === 0 ? "±0h" : (diff > 0 ? "+" : "") + diff + "h") : ""
                            color: diff === 0 ? wm.gold : Theme.muted
                            font { family: Theme.mono; pixelSize: 12 * wm.u }
                        }
                    }
                }
            }
        }
    }
}
