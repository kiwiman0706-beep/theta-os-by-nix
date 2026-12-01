import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// SECURED の中央：画面全体の世界地図（太平洋中心）。枠を持たず、上下の端をぼかして背景に溶け込ませる。
//   昼と夜（太陽高度から計算、薄明も段階的に）・太陽の真下の地点・日付変更線と両側の日付・0 時の線
//   都市の印と現地時刻（OS のタイムゾーンで計算するので夏時間も正しい）・自分の場所の日の出と日の入り
// 陸地と海岸線は theta-theme が画面の幅で map.png に書き出す（上下の端は透明にぼかし済み）。クリックは下へ通す。
PanelWindow {
    id: wm
    readonly property var cfg: Theme.t.core ?? ({})
    readonly property var proj: cfg.map ?? ({ center: 150, top: 84, bottom: -66, fade: 0.16 })
    readonly property real left: proj.center - 180
    readonly property real sh: screen ? screen.height : 1080
    readonly property real sw: screen ? screen.width : 1920
    readonly property real u: sh / 1080
    readonly property real ratio: (proj.top - proj.bottom) / 360
    // 世界全体が幅いっぱいに入る大きさ（縦長の画面では高さに合わせる）。余った上下はぼかしで背景につながる
    readonly property real mapW: Math.min(sw, sh / ratio)
    readonly property real mapH: mapW * ratio
    readonly property real mapX: (sw - mapW) / 2
    readonly property real mapY: (sh - mapH) / 2 + 12 * u

    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "theta-map"
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}

    readonly property color gold: Theme.accent
    readonly property var days: ["日", "月", "火", "水", "木", "金", "土"]
    readonly property var daysEn: ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]

    // ── 自分の場所（~/.config/theta/location.json）
    property var home: ({ name: "TOKYO", en: "TOKYO", lat: 35.68, lon: 139.77 })
    FileView {
        path: Quickshell.env("HOME") + "/.config/theta/location.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { wm.home = JSON.parse(text()); } catch (e) {} }
    }

    // ── 都市（theme の core.cities）と現地時刻（TZ=… date で OS に聞く）
    readonly property var cities: cfg.cities ?? [
        { name: "東京", en: "TOKYO", tz: "Asia/Tokyo", lat: 35.68, lon: 139.77 },
        { name: "ニューヨーク", en: "NEW YORK", tz: "America/New_York", lat: 40.71, lon: -74.01 },
        { name: "ロンドン", en: "LONDON", tz: "Europe/London", lat: 51.51, lon: -0.13 }
    ]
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
    function offHours(off) { if (!off) return 0; const s = off[0] === "-" ? -1 : 1; return s * (Number(off.slice(1, 3)) + Number(off.slice(3, 5)) / 60); }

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

    function x(lon) { return mapX + ((lon - left) % 360 + 360) % 360 / 360 * mapW; }
    function y(lat) { return mapY + (proj.top - lat) / (proj.top - proj.bottom) * mapH; }

    // 自分の場所の日の出・日の入り（太陽の中心が -0.833 度）。時刻は自分の場所の時刻帯で
    function sunTimes() {
        const rad = Math.PI / 180, lat = home.lat * rad, dec = sun.decl;
        const c = (Math.sin(-0.833 * rad) - Math.sin(lat) * Math.sin(dec)) / (Math.cos(lat) * Math.cos(dec));
        if (c > 1) return "POLAR NIGHT";
        if (c < -1) return "MIDNIGHT SUN";
        const h0 = Math.acos(c) / rad;
        const noonUtc = 12 - home.lon / 15 - sun.eqt / 60;
        const base = Date.UTC(Sys.now.getUTCFullYear(), Sys.now.getUTCMonth(), Sys.now.getUTCDate());
        const tm = cityTimes[home.tz ?? cities[0].tz];
        const off = tm ? offHours(tm.off) : 0;
        const fmt = h => { const dd = new Date(base + (h + off) * 3600000); return Sys.pad(dd.getUTCHours()) + ":" + Sys.pad(dd.getUTCMinutes()); };
        return "SUNRISE " + fmt(noonUtc - h0 / 15) + "   ·   SUNSET " + fmt(noonUtc + h0 / 15);
    }

    // 日付変更線（実際の折れ曲がりの近似）
    readonly property var idl: [
        [180, 90], [180, 75], [-169, 68.3], [-169, 65.5], [170, 52.5], [180, 48], [180, 5],
        [-150, 5], [-150, -12], [-171, -13.5], [-172.5, -15], [-172.5, -45], [180, -51.5], [180, -90]
    ]
    // 上下の端のぼかし（地図の画像と同じ）
    function fadeAt(frac) {
        const f = proj.fade ?? 0.16;
        if (f <= 0) return 1;
        const e = Math.min(frac, 1 - frac) / f;
        return Math.pow(Math.max(0, Math.min(1, e)), 1.5);
    }

    // ── 陸地と海岸線
    Image {
        x: wm.mapX; y: wm.mapY; width: wm.mapW; height: wm.mapH
        source: Theme.t.render ? "file://" + Theme.t.render + "/map.png" : ""
        smooth: true
        cache: false
    }

    // ── 夜：小さな格子で太陽高度を計算して、なめらかに拡大
    Canvas {
        id: night
        x: wm.mapX; y: wm.mapY
        width: 320; height: Math.round(320 * wm.ratio)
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
                const fr = (j + 0.5) / height;
                const fade = wm.fadeAt(fr);
                if (fade <= 0) continue;
                const lat = (wm.proj.top - fr * (wm.proj.top - wm.proj.bottom)) * rad;
                const sl = Math.sin(lat), cl = Math.cos(lat);
                for (let i = 0; i < width; i++) {
                    const lon = wm.left + (i + 0.5) / width * 360;
                    const alt = Math.asin(sl * sd + cl * cd * Math.cos((lon - wm.sun.lon) * rad)) / rad;
                    // 0 度（日の入り）〜 -18 度（天文薄明の終わり）で暗くなる
                    const k = Math.max(0, Math.min(1, (0.5 - alt) / 18.5));
                    if (k <= 0) continue;
                    ctx.fillStyle = Qt.rgba(0.004, 0.012, 0.04, k * 0.62 * fade);
                    ctx.fillRect(i, j, 1, 1);
                }
            }
        }
        Component.onCompleted: requestPaint()
    }

    // ── 0 時の線（地方平均時で 0:00）
    Rectangle {
        readonly property real lon: ((-15 * wm.sun.hrs + 540) % 360) - 180
        x: wm.x(lon) - 0.5; y: wm.mapY + wm.mapH * 0.12
        width: 1; height: wm.mapH * 0.76
        gradient: Gradient {
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: 0.2; color: Qt.rgba(1, 1, 1, 0.28) }
            GradientStop { position: 0.8; color: Qt.rgba(1, 1, 1, 0.28) }
            GradientStop { position: 1; color: "transparent" }
        }
        Text {
            x: -width - 6 * wm.u; y: wm.mapH * 0.08
            text: "0:00"
            color: Qt.rgba(1, 1, 1, 0.55)
            font { family: Theme.mono; pixelSize: 12 * wm.u }
        }
    }

    // ── 日付変更線と両側の日付
    Canvas {
        anchors.fill: parent
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.lineWidth = 1.5 * wm.u;
            ctx.setLineDash([6, 5]);
            // 線分ごとに上下のぼかしを掛ける
            for (let i = 1; i < wm.idl.length; i++) {
                const a = wm.idl[i - 1], b = wm.idl[i];
                const ax = wm.x(a[0] === 180 ? 179.999 : a[0]), ay = wm.y(a[1]);
                const bx = wm.x(b[0] === 180 ? 179.999 : b[0]), by = wm.y(b[1]);
                const fr = ((ay + by) / 2 - wm.mapY) / wm.mapH;
                ctx.strokeStyle = Qt.rgba(wm.gold.r, wm.gold.g, wm.gold.b, 0.75 * wm.fadeAt(Math.max(0, Math.min(1, fr))));
                ctx.beginPath(); ctx.moveTo(ax, ay); ctx.lineTo(bx, by); ctx.stroke();
            }
        }
        Component.onCompleted: requestPaint()
        Connections { target: wm; function onMapWChanged() { parent.requestPaint(); } }
    }
    Row {
        readonly property var west: new Date(Sys.now.getTime() + (Sys.now.getTimezoneOffset() + 720) * 60000)
        readonly property var east: new Date(Sys.now.getTime() + (Sys.now.getTimezoneOffset() - 720) * 60000)
        x: wm.x(180) - westLabel.width - 10 * wm.u
        y: wm.y(62)
        spacing: 20 * wm.u
        Text {
            id: westLabel
            text: "◀ " + Qt.formatDateTime(parent.west, "MM/dd") + " " + wm.daysEn[parent.west.getDay()]
            color: wm.gold; style: Text.Outline; styleColor: "#000814"
            font { family: Theme.mono; pixelSize: 13 * wm.u }
        }
        Text {
            text: Qt.formatDateTime(parent.east, "MM/dd") + " " + wm.daysEn[parent.east.getDay()] + " ▶"
            color: Theme.muted; style: Text.Outline; styleColor: "#000814"
            font { family: Theme.mono; pixelSize: 13 * wm.u }
        }
    }
    Text {
        x: wm.x(180) + 8 * wm.u; y: wm.y(-38)
        text: "INTERNATIONAL DATE LINE"
        color: Qt.rgba(wm.gold.r, wm.gold.g, wm.gold.b, 0.8)
        font { family: Theme.mono; pixelSize: 11 * wm.u; letterSpacing: 2 }
    }

    // ── 太陽の真下の地点
    Item {
        x: wm.x(wm.sun.lon); y: wm.y(wm.sun.decl * 180 / Math.PI)
        Rectangle { x: -16 * wm.u; y: -16 * wm.u; width: 32 * wm.u; height: width; radius: width / 2
            color: Qt.rgba(1, 0.85, 0.4, 0.12) }
        Rectangle { x: -6 * wm.u; y: -6 * wm.u; width: 12 * wm.u; height: width; radius: width / 2
            color: "#FFD86B"; border { width: 1; color: "#3A2A0C" } }
    }

    // ── 都市
    Repeater {
        model: wm.cities
        delegate: Item {
            required property var modelData
            readonly property bool isHome: Math.abs(modelData.lat - wm.home.lat) < 0.5 && Math.abs(modelData.lon - wm.home.lon) < 0.5
            readonly property var tm: wm.cityTimes[modelData.tz]
            x: wm.x(modelData.lon); y: wm.y(modelData.lat)
            Rectangle {
                x: -width / 2; y: -height / 2
                width: (isHome ? 11 : 7) * wm.u; height: width
                rotation: isHome ? 45 : 0
                radius: isHome ? 0 : width / 2
                color: isHome ? Theme.highlight : wm.gold
                border { width: 1; color: "#000000" }
            }
            Text {
                x: (modelData.dx ?? 9) * wm.u
                y: (modelData.dy ?? -9) * wm.u - height / 2
                text: modelData.en + "  " + (tm ? tm.time : "--:--")
                color: isHome ? Theme.highlight : Theme.fg
                style: Text.Outline; styleColor: "#000814"
                font { family: Theme.mono; pixelSize: 13 * wm.u }
            }
        }
    }

    // ── 左上：見出しと UTC・日の出・日の入り（枠なし）
    Column {
        x: 30; y: 76
        spacing: 4
        Row {
            spacing: 10
            Text { text: "WORLD STATUS"; color: wm.gold; font { family: Theme.display; pixelSize: 22; letterSpacing: 2 } }
            Text { text: "GLOBAL TIME & DAYLIGHT"; color: Theme.muted; font { family: Theme.mono; pixelSize: 12; letterSpacing: 2 } anchors.verticalCenter: parent.verticalCenter }
        }
        Rectangle { width: 300; height: 1; gradient: Gradient { orientation: Gradient.Horizontal
            GradientStop { position: 0; color: wm.gold } GradientStop { position: 1; color: "transparent" } } }
        Text {
            text: "UTC " + Qt.formatDateTime(new Date(Sys.now.getTime() + Sys.now.getTimezoneOffset() * 60000), "yyyy.MM.dd  HH:mm:ss")
            color: Theme.fg; font { family: Theme.mono; pixelSize: 14 }
        }
        Text {
            text: (wm.home.en ?? wm.home.name).toUpperCase() + "   ·   " + wm.sunTimes()
            color: Theme.muted; font { family: Theme.mono; pixelSize: 13; letterSpacing: 1 }
        }
    }

    // ── 右下：都市の時計（枠なし、上に金の細線だけ）
    Row {
        anchors { right: parent.right; bottom: parent.bottom; rightMargin: 30; bottomMargin: 30 }
        spacing: 14 * wm.u
        Repeater {
            model: wm.cities
            delegate: Column {
                required property var modelData
                readonly property var tm: wm.cityTimes[modelData.tz]
                readonly property var homeTm: wm.cityTimes[wm.home.tz ?? wm.cities[0].tz]
                readonly property real diff: tm && homeTm ? wm.offHours(tm.off) - wm.offHours(homeTm.off) : 0
                width: 112 * wm.u
                spacing: 2 * wm.u
                Rectangle { width: parent.width; height: 1; color: Qt.rgba(wm.gold.r, wm.gold.g, wm.gold.b, diff === 0 ? 0.9 : 0.45) }
                Text { text: modelData.en ?? modelData.name; color: Theme.muted; font { family: Theme.mono; pixelSize: 12 * wm.u; letterSpacing: 2 } }
                Text {
                    text: tm ? tm.time : "--:--"
                    color: diff === 0 ? Theme.highlight : Theme.fg
                    style: Text.Raised; styleColor: "#000814"
                    font { family: Theme.display; pixelSize: 30 * wm.u; letterSpacing: 1 }
                }
                Text {
                    text: tm ? tm.date + " " + wm.daysEn[tm.wday] + "  " + (diff === 0 ? "±0h" : (diff > 0 ? "+" : "") + diff + "h") : ""
                    color: diff === 0 ? wm.gold : Theme.faint
                    font { family: Theme.mono; pixelSize: 11 * wm.u }
                }
            }
        }
    }
}
