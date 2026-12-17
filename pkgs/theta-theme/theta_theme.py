#!/usr/bin/env python3
"""theta-theme — Theta OS のテーマ切替とアイコン生成。

テーマ 1 つ = JSON 1 つ（themes/*.json と ~/.config/theta/themes/*.json）。
apply すると、各アプリの設定を ~/.local/state/theta/render/<名前>/ に書き出し、
~/.local/state/theta/current をそこへ向けて、動いているものを読み直させる。
各アプリの設定ファイルは current の中を参照しているので、ビルドも再起動も要らない。

  theta-theme list                 テーマの一覧
  theta-theme apply <名前>         切り替える
  theta-theme menu                 選ぶ画面（Rofi）
  theta-theme boot                 ログイン時（壁紙・バー・通知を起動）
  theta-theme icons [名前]         Gemini でアイコンを描き直す
  theta-theme key                  Gemini の API キーを入れる
  theta-theme render <名前> <出力先> 書き出しだけ（確認用）
"""

from __future__ import annotations

import argparse
import base64
import concurrent.futures
import configparser
import hashlib
import io
import json
import math
import os
import re
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

HOME = Path.home()
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME", HOME / ".config")) / "theta"
STATE = Path(os.environ.get("XDG_STATE_HOME", HOME / ".local/state")) / "theta"
CACHE = Path(os.environ.get("XDG_CACHE_HOME", HOME / ".cache")) / "theta"
DATA = Path(os.environ.get("XDG_DATA_HOME", HOME / ".local/share"))
BUILTIN = Path(os.environ.get("THETA_THEMES_DIR", Path(__file__).resolve().parent.parent / "themes"))
FONTS_DIR = os.environ.get("THETA_FONTS_DIR", "")
ASSETS_DIR = Path(os.environ.get("THETA_ASSETS_DIR", Path(__file__).resolve().parents[2] / "assets"))
IS_VM = os.environ.get("THETA_VM") == "1"
DEFAULT_THEME = "secured"

# ---------------------------------------------------------------- テーマ


def theme_dirs() -> list[Path]:
    return [BUILTIN, CONFIG / "themes"]


def load_themes() -> dict[str, dict]:
    themes: dict[str, dict] = {}
    for d in theme_dirs():
        if not d.is_dir():
            continue
        for f in sorted(d.glob("*.json")):
            try:
                t = json.loads(f.read_text(encoding="utf-8"))
            except (OSError, json.JSONDecodeError) as e:
                print(f"読めないテーマ {f}: {e}", file=sys.stderr)
                continue
            t.setdefault("name", f.stem)
            themes[t["name"]] = fill_defaults(t)
    return themes


def fill_defaults(t: dict) -> dict:
    c = t.setdefault("colors", {})
    dark = t.get("mode", "dark") == "dark"
    c.setdefault("bg", "#0A0A0B" if dark else "#F4F3EE")
    c.setdefault("panel", c["bg"])
    c.setdefault("raised", c["panel"])
    c.setdefault("fg", "#EDEDED" if dark else "#121212")
    c.setdefault("muted", c["fg"])
    c.setdefault("faint", c["muted"])
    c.setdefault("line", c["muted"])
    c.setdefault("accent", "#FF6B1A")
    c.setdefault("onAccent", c["bg"])
    c.setdefault("accent2", c["accent"])
    c.setdefault("accent3", c["accent"])
    c.setdefault("launch", c["accent3"])
    c.setdefault("highlight", "#FFFFFF")
    c.setdefault("shade", "#9A9A9A")
    term = t.setdefault("terminal", {})
    term.setdefault("background", c["bg"])
    term.setdefault("foreground", c["fg"])
    term.setdefault("cursor", c["accent"])
    term.setdefault("selection_background", c["accent"])
    term.setdefault("selection_foreground", c["onAccent"])
    f = t.setdefault("fonts", {})
    f.setdefault("ui", "Noto Sans CJK JP")
    f.setdefault("mono", "JetBrainsMono Nerd Font")
    f.setdefault("display", f["ui"])
    f.setdefault("terminal", "JetBrainsMono Nerd Font")
    s = t.setdefault("shape", {})
    s.setdefault("radius", 8)
    s.setdefault("border", 2)
    s.setdefault("gaps_in", 2)
    s.setdefault("gaps_out", 4)
    e = t.setdefault("effects", {})
    e.setdefault("shadow", "soft")
    e.setdefault("blur", False)
    e.setdefault("inactive_opacity", 1.0)
    e.setdefault("animation", "smooth")
    t.setdefault("style", "hud")
    # 「ガラス」：ターミナル・メニュー・通知・シェルの板の地を、この色の半透明にする（無ければ不透明のまま）
    t.setdefault("glass", None)
    t.setdefault("bar", {}).setdefault("position", "top")
    t.setdefault("wallpaper", {}).setdefault("kind", "solid")
    i = t.setdefault("icons", {})
    i.setdefault("mode", "tone3")
    i.setdefault("family", "hud")
    i.setdefault("base", "Papirus-Dark" if dark else "Papirus")
    t.setdefault("label", t["name"].upper())
    t.setdefault("description", "")
    return t


def current_name() -> str:
    try:
        return (STATE / "theme").read_text().strip() or DEFAULT_THEME
    except OSError:
        return DEFAULT_THEME


# ---------------------------------------------------------------- 色の小道具


def rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def hx(h: str) -> str:
    """'#AABBCC' -> 'AABBCC'"""
    return h.lstrip("#")[:6].lower()


def glass(t: dict, fallback: str) -> tuple[str, float]:
    """地の色と不透明度。テーマに glass があればその色の半透明、無ければ fallback の不透明。"""
    g = t.get("glass")
    return (g["color"], float(g.get("alpha", 0.78))) if g else (fallback, 1.0)


def opacity_pref(name: str) -> float | None:
    """透け具合のつまみ（テーマごと。0.5〜1.0）。決めていなければ None（テーマのまま）"""
    v = (prefs().get("opacity") or {}).get(name)
    try:
        return max(0.5, min(1.0, float(v))) if v is not None else None
    except (TypeError, ValueError):
        return None


def with_opacity(t: dict) -> dict:
    """つまみの値でテーマの glass を上書きした写し。shell.json 用に opacity（0.5〜1.0）も入れる"""
    v = opacity_pref(t["name"])
    base = t.get("glass")
    t = dict(t, glass_base=base)
    if v is not None:
        t["glass"] = {"color": (base or {}).get("color", t["terminal"]["background"]), "alpha": v}
    t["opacity"] = v if v is not None else (float(base.get("alpha", 0.78)) if base else 1.0)
    t["glass_k"] = v if v is not None else 1.0  # シェルの帯（上下のバー）の透け具合に掛ける
    return t


def aa(alpha: float) -> str:
    """不透明度を #RRGGBBAA の AA に"""
    return f"{round(alpha * 255):02X}"


def hypr(h: str, alpha: str = "ff") -> str:
    return f"rgba({hx(h)}{alpha})"


def rgba_css(h: str, a: float) -> str:
    r, g, b = rgb(h)
    return f"rgba({r}, {g}, {b}, {a})"


def mix(a: str, b: str, t: float) -> str:
    ra, ga, ba = rgb(a)
    rb, gb, bb = rgb(b)
    return "#%02X%02X%02X" % (round(ra + (rb - ra) * t), round(ga + (gb - ga) * t), round(ba + (bb - ba) * t))


# ---------------------------------------------------------------- Hyprland

ANIMATIONS = {
    "snappy": [
        "bezier = theta, 0.2, 0.9, 0.1, 1",
        "animation = windows, 1, 3, theta, slide",
        "animation = windowsOut, 1, 3, theta, slide",
        "animation = border, 1, 4, default",
        "animation = fade, 1, 3, theta",
        "animation = workspaces, 1, 3, theta, slide",
    ],
    "smooth": [
        "bezier = theta, 0.25, 1, 0.5, 1",
        "animation = windows, 1, 5, theta, popin 85%",
        "animation = windowsOut, 1, 4, theta, popin 85%",
        "animation = border, 1, 8, default",
        "animation = fade, 1, 5, theta",
        "animation = workspaces, 1, 5, theta, slidefade 20%",
    ],
    # SECURED：少し大きめに現れて縮んで着地し（C）、開いた瞬間に枠の金の光が一周する（D）
    "secured": [
        "bezier = theta, 0.16, 1, 0.3, 1",
        "bezier = land, 0.22, 1, 0.36, 1",
        "bezier = sweep, 0.45, 0, 0.25, 1",
        "animation = windowsIn, 1, 3.4, land, popin 106%",
        "animation = windowsOut, 1, 2.4, theta, popin 94%",
        "animation = windowsMove, 1, 3.5, theta",
        "animation = fadeIn, 1, 2.6, theta",
        "animation = fadeOut, 1, 2.2, theta",
        "animation = border, 1, 5, theta",
        "animation = borderangle, 1, 11, sweep, once",
        "animation = workspaces, 1, 4, theta, slidefade 12%",
    ],
    "bouncy": [
        "bezier = theta, 0.05, 0.9, 0.1, 1.12",
        "bezier = thetaOut, 0.3, 0, 0.8, 0.15",
        "animation = windows, 1, 5, theta, popin 60%",
        "animation = windowsOut, 1, 4, thetaOut, popin 60%",
        "animation = border, 1, 6, default",
        "animation = fade, 1, 4, default",
        "animation = workspaces, 1, 5, theta, slidevert",
    ],
}


def windowbar_on() -> bool:
    """窓の上の細い帯（hyprbars）を出すか（prefs.json の windowbar。初めは出す）。"""
    return prefs().get("windowbar", True) is not False


def render_windowbar(t: dict) -> list[str]:
    """窓の上の細い帯と × （Hyprland の追加部品 hyprbars）。色と字はテーマに合わせる。"""
    c, f = t["colors"], t["fonts"]
    on_btn = hypr(c["accent"])
    return [
        "plugin {",
        "    hyprbars {",
        f"        enabled = {'true' if windowbar_on() else 'false'}",
        "        bar_height = 24",
        f"        bar_color = {hypr(c['panel'], 'f0')}",
        f"        col.text = {hypr(c['fg'])}",
        f"        bar_text_font = {f['ui']}",
        "        bar_text_size = 10",
        "        bar_text_align = left",
        "        bar_part_of_window = true",
        "        bar_precedence_over_border = true",  # 枠が帯ごと窓を囲む
        "        bar_padding = 10",
        "        bar_button_padding = 6",
        f"        inactive_button_color = {hypr('#000000', '00')}",
        "        on_double_click = hyprctl dispatch fullscreen 1",
        # 右から：閉じる・最大化（記号は hyprbars が "sans" の字で描くので、どの字にもある × と □）
        f"        hyprbars-button = {hypr('#000000', '00')}, 20, ×, hyprctl dispatch killactive, {on_btn}",
        f"        hyprbars-button = {hypr('#000000', '00')}, 20, □, hyprctl dispatch fullscreen 1, {on_btn}",
        "    }",
        "}",
    ]


def set_windowbar(mode: str) -> None:
    """theta-theme windowbar on|off|toggle：帯を出す・消す。次の起動やテーマの切り替えでも覚えている。"""
    on = (not windowbar_on()) if mode == "toggle" else mode == "on"
    set_pref("windowbar", on)
    cur = STATE / "current"
    if (cur / "theme.json").exists():
        try:
            (cur / "hyprland.conf").write_text(render_hyprland(json.loads((cur / "theme.json").read_text())))
        except (OSError, ValueError, KeyError):
            pass
    run("hyprctl", "keyword", "plugin:hyprbars:enabled", "true" if on else "false")
    run("notify-send", "-a", "Theta", "窓のタイトルバー", "オン（× で閉じる）" if on else "オフ")
    print("on" if on else "off")


def render_hyprland(t: dict) -> str:
    c, s, e = t["colors"], t["shape"], t["effects"]
    if t["style"] == "gazee":
        # 左上が明るく右下が暗い縁（立体の窓）
        active = f"{hypr(c['highlight'])} {hypr(c['shade'])} {hypr(c['line'])} 135deg"
        inactive = f"{hypr(c['raised'])} {hypr(c['shade'])} 135deg"
    else:
        active = hypr(c["accent"])
        inactive = hypr(c["line"])
    fr = t.get("frame") or {}
    if fr.get("active"):
        # テーマで枠の色を決める（複数色ならグラデーション）
        cols = fr["active"] if isinstance(fr["active"], list) else [fr["active"]]
        active = " ".join(hypr(x) for x in cols) + (f" {fr.get('angle', 45)}deg" if len(cols) > 1 else "")
    if fr.get("inactive"):
        inactive = hypr(fr["inactive"])
    shadow = e["shadow"]
    blur = e["blur"] and not IS_VM
    lines = [
        f"# theta-theme: {t['name']}（自動生成。直接書き換えない）",
        "general {",
        f"    col.active_border = {active}",
        f"    col.inactive_border = {inactive}",
        f"    border_size = {s['border']}",
        f"    gaps_in = {s['gaps_in']}",
        f"    gaps_out = {s['gaps_out']}",
        "}",
        "decoration {",
        f"    rounding = {s['radius']}",
        "    active_opacity = 1.0",
        f"    inactive_opacity = {e['inactive_opacity']}",
        "    blur {",
        f"        enabled = {'true' if blur else 'false'}",
        # 軽いぼかし（後ろの壁紙がほぼそのまま見える。内蔵 GPU の GPD・MacBook Air でも軽い）
        "        size = 5",
        "        passes = 1",
        "        vibrancy = 0.2",
        "        new_optimizations = true",
        "    }",
        "    shadow {",
        f"        enabled = {'false' if shadow == 'none' else 'true'}",
    ]
    if shadow == "hard":
        lines += [
            "        range = 1",
            "        sharp = true",
            "        offset = 3 3",
            f"        color = {hypr('#000000', '59')}",
        ]
    elif shadow == "glow":
        # 窓のふちに細い色の光（SECURED の青い光）。広げると後ろの窓が見えにくく、小さな画面でじゃまになる
        lines += [
            "        range = 6",
            "        render_power = 3",
            "        sharp = false",
            "        offset = 0 0",
            f"        color = {hypr(fr.get('glow', c['accent2']), '77')}",
            f"        color_inactive = {hypr('#000000', '66')}",
        ]
    else:
        lines += [
            "        range = 8",
            "        render_power = 3",
            "        sharp = false",
            "        offset = 0 2",
            f"        color = {hypr('#000000', '55')}",
        ]
    lines += [
        "    }",
        "}",
        "animations {",
        "    enabled = true",
        *("    " + a for a in ANIMATIONS.get(e["animation"], ANIMATIONS["smooth"])),
        "}",
        "misc {",
        f"    background_color = {hypr(c['bg'])}",
        "}",
        "group {",
        f"    col.border_active = {hypr(c['accent'])}",
        f"    col.border_inactive = {hypr(c['line'])}",
        "}",
        *render_windowbar(t),
    ]
    if blur:
        # バー・ドック・板・ランチャー・通知の後ろもすりガラスに（透けている所だけ。デスクトップの絵の層は除く）
        ns = "^(theta-(bar|dock|dock-menu|drawer|notes|overview|rail|search|stage|start|toast)|rofi|notifications)$"
        lines += [f"layerrule = blur on, match:namespace {ns}",
                  f"layerrule = ignore_alpha 0.02, match:namespace {ns}"]
    return "\n".join(lines) + "\n"


# ---------------------------------------------------------------- Kitty / Rofi / 通知 / GTK / 画面ロック


def render_kitty(t: dict) -> str:
    term, f = t["terminal"], t["fonts"]
    out = [
        f"# theta-theme: {t['name']}",
        f"font_family {f['terminal']}",
        f"background {glass(t, term['background'])[0]}",
        f"foreground {term['foreground']}",
        f"cursor {term['cursor']}",
        f"selection_background {term['selection_background']}",
        f"selection_foreground {term['selection_foreground']}",
        f"active_border_color {t['colors']['accent']}",
        f"url_color {t['colors']['accent']}",
        f"background_opacity {glass(t, term['background'])[1]}",
        f"window_padding_width {14 if t['style'] == 'gazee' else 10}",
    ]
    for i, col in enumerate(term.get("ansi", [])[:16]):
        out.append(f"color{i} {col}")
    return "\n".join(out) + "\n"


def render_ghostty(t: dict) -> str:
    term, f = t["terminal"], t["fonts"]
    bg, alpha = glass(t, term["background"])
    out = [
        f"# theta-theme: {t['name']}",
        f"font-family = {f['terminal']}",
        f"background = {bg}",
        f"foreground = {term['foreground']}",
        f"cursor-color = {term['cursor']}",
        f"selection-background = {term['selection_background']}",
        f"selection-foreground = {term['selection_foreground']}",
        f"background-opacity = {alpha}",
        f"window-padding-x = {14 if t['style'] == 'gazee' else 10}",
        f"window-padding-y = {14 if t['style'] == 'gazee' else 10}",
    ]
    for i, col in enumerate(term.get("ansi", [])[:16]):
        out.append(f"palette = {i}={col}")
    return "\n".join(out) + "\n"


def render_niri(t: dict) -> str:
    """Niri（2 つめのセッション）の色。~/.config/niri/config.kdl が include する。Niri はファイルの変化で読み直す"""
    c = t["colors"]
    return f"""// theta-theme: {t['name']}
layout {{
    focus-ring {{
        width 2
        active-color "{c['accent']}"
        inactive-color "{c['line']}"
    }}
    insert-hint {{
        color "{c['accent']}80"
    }}
}}
overview {{
    backdrop-color "{c['bg']}"
}}
"""


def render_rofi(t: dict) -> str:
    c, f = t["colors"], t["fonts"]
    label = {"gazee": "アプリ", "agency": "SECURE LAUNCH"}.get(t["style"], "RUN")
    head = (f'/* theta-theme: {t["name"]} */\n'
            f'configuration {{ icon-theme: "{icon_theme_name(t)}"; show-icons: true; }}\n'
            f'textbox-label {{ str: "{label}"; expand: false; }}\n')
    if t["style"] == "gazee":
        return head + f"""* {{ font: "{f['ui']} 12"; background-color: transparent; text-color: {c['fg']}; }}
window {{ width: 720px; background-color: {c['panel']}; border: 3px; border-color: {c['line']}; border-radius: 3px; padding: 0; }}
mainbox {{ children: [ inputbar, listview ]; spacing: 0; }}
inputbar {{ children: [ textbox-label, entry ]; background-color: {c['accent2']}; padding: 8px 10px; spacing: 10px; }}
textbox-label {{ background-color: {c['accent']}; text-color: {c['onAccent']}; padding: 2px 10px; vertical-align: 0.5; border: 2px; border-color: {c['line']}; }}
entry {{ background-color: #FFFFFF; text-color: {c['fg']}; padding: 3px 8px; border: 2px 0 0 2px; border-color: {c['line']}; placeholder: "さがす…"; placeholder-color: {c['faint']}; }}
listview {{ columns: 5; lines: 3; padding: 14px; spacing: 6px; fixed-height: true; }}
element {{ orientation: vertical; padding: 10px 4px; border-radius: 2px; }}
element-icon {{ size: 56px; horizontal-align: 0.5; }}
element-text {{ horizontal-align: 0.5; vertical-align: 0.5; }}
element selected {{ background-color: {c['accent2']}; }}
element selected element-text {{ text-color: #FFFFFF; }}
"""
    if t["style"] == "agency":
        return head + f"""* {{ font: "{f['ui']} 12"; background-color: transparent; text-color: {c['fg']}; }}
window {{ width: 680px; background-color: {glass(t, c['bg'])[0]}{aa(glass(t, c['bg'])[1]) if t.get('glass') else 'EE'}; border: 2px; border-color: {c['accent']}; border-radius: 3px; padding: 4px; }}
mainbox {{ children: [ inputbar, listview ]; spacing: 0; border: 1px; border-color: {c['line']}; }}
inputbar {{ children: [ textbox-label, entry ]; padding: 12px 16px; spacing: 16px; background-color: {'#FFFFFF0A' if t.get('glass') else c['panel']}; border: 0 0 1px 0; border-color: {c['accent']}; }}
textbox-label {{ text-color: {c['accent']}; font: "{f['display']} 17"; vertical-align: 0.5; }}
entry {{ placeholder: "アプリ・ファイルを検索"; placeholder-color: {c['faint']}; vertical-align: 0.5; }}
listview {{ lines: 8; padding: 6px 0; fixed-height: false; }}
element {{ padding: 7px 16px; spacing: 14px; border: 0 0 0 3px; border-color: transparent; }}
element-icon {{ size: 36px; }}
element selected {{ background-color: {c['accent'] + '2E' if t.get('glass') else c['raised']}; border-color: {c['accent']}; }}
element selected element-text {{ text-color: {c['highlight']}; }}
"""
    return head + f"""* {{ font: "{f['mono']} 13"; background-color: transparent; text-color: {c['fg']}; }}
window {{ width: 620px; background-color: {c['bg']}; border: 1px; border-color: {c['accent']}; border-radius: 0; padding: 0; }}
mainbox {{ children: [ inputbar, listview ]; spacing: 0; }}
inputbar {{ children: [ textbox-label, entry ]; padding: 12px 14px; spacing: 12px; border: 0 0 1px 0; border-color: {c['line']}; }}
textbox-label {{ text-color: {c['accent']}; font: "{f['display']} 15"; vertical-align: 0.5; }}
entry {{ placeholder: "SEARCH"; placeholder-color: {c['faint']}; }}
listview {{ lines: 9; padding: 6px 0; fixed-height: false; }}
element {{ padding: 6px 14px; spacing: 14px; border: 0 0 0 3px; border-color: transparent; }}
element-icon {{ size: 34px; }}
element selected {{ background-color: {c['raised']}; border-color: {c['accent']}; }}
element selected element-text {{ text-color: {c['accent']}; }}
"""


def render_mako(t: dict) -> str:
    c, f = t["colors"], t["fonts"]
    gazee = t["style"] == "gazee"
    # 起動の画面（Plymouth）と同じ金の紋章を、パネルの上に（無ければパネルだけ。パネルは紋章のぶん下げる）
    seal = os.environ.get("THETA_LOCK_SEAL", "")
    dy = -90 if seal and Path(seal).exists() else 0
    seal_block = f"""image {{
    path = {seal}
    size = 250
    rounding = -1
    border_size = 0
    position = 0, 190
    halign = center
    valign = center
}}
""" if dy else ""
    return f"""# theta-theme: {t['name']}
font={f['ui'] if gazee else f['mono']} 11
background-color={glass(t, c['panel'])[0]}{aa(glass(t, c['panel'])[1])}
text-color={c['fg']}
border-color={c['line'] if gazee else c['accent']}
border-size={3 if gazee else 1}
border-radius={3 if gazee else 0}
padding=12
margin=14
width=380
default-timeout=6000
icon-path=/run/current-system/sw/share/icons/{t['icons']['base']}

[urgency=high]
border-color={c['launch'] if gazee else c['accent']}
default-timeout=0

# 下のバーのベルを右クリック：通知を止める（届いた通知は残り、ベルを押せば出し直せる）
[mode=do-not-disturb]
invisible=1
"""


def render_gtk_css(t: dict) -> str:
    c = t["colors"]
    pairs = {
        "accent_color": c["accent2"] if t["style"] == "gazee" else c["accent"],
        "accent_bg_color": c["accent2"] if t["style"] == "gazee" else c["accent"],
        "accent_fg_color": "#FFFFFF" if t["style"] == "gazee" else c["onAccent"],
        "window_bg_color": c["panel"],
        "window_fg_color": c["fg"],
        "view_bg_color": c["bg"] if t["mode"] == "dark" else "#FFFFFF",
        "view_fg_color": c["fg"],
        "headerbar_bg_color": c["raised"],
        "headerbar_fg_color": c["fg"],
        "sidebar_bg_color": c["raised"],
        "sidebar_fg_color": c["fg"],
        "card_bg_color": c["raised"],
        "card_fg_color": c["fg"],
        "popover_bg_color": c["panel"],
        "popover_fg_color": c["fg"],
        "dialog_bg_color": c["panel"],
        "dialog_fg_color": c["fg"],
        "borders": c["line"],
    }
    op = t.get("opacity", 1.0) if opacity_pref(t["name"]) is not None else 1.0
    if op < 1.0:
        # 透け具合のつまみ：窓の地・見出し・横の列を半透明に（後ろは Hyprland がぼかす）
        for k in ("window_bg_color", "view_bg_color", "headerbar_bg_color", "sidebar_bg_color"):
            pairs[k] = f"alpha({pairs[k]}, {op:.2f})"
    return f"/* theta-theme: {t['name']} */\n" + "".join(f"@define-color {k} {v};\n" for k, v in pairs.items())


def lock_screen() -> tuple[float, float, float]:
    """いちばん大きい画面の、論理の幅・高さ（回転とスケールを済ませたもの）とスケール。hyprlock の位置は論理の大きさで決める"""
    best = None
    try:
        if on_niri():
            out = subprocess.run(["niri", "msg", "-j", "outputs"], capture_output=True, text=True, timeout=3).stdout
            for o in json.loads(out).values():
                lg = o.get("logical") or {}
                if lg.get("width"):
                    cand = (lg["width"], lg["height"], lg.get("scale", 1.0))
                    best = max(best or cand, cand, key=lambda x: x[0] * x[1])
        else:
            out = subprocess.run(["hyprctl", "-j", "monitors"], capture_output=True, text=True, timeout=3).stdout
            for m in json.loads(out):
                w, h, sc = m["width"], m["height"], m.get("scale", 1.0) or 1.0
                if m.get("transform", 0) % 2:
                    w, h = h, w
                cand = (w / sc, h / sc, sc)
                best = max(best or cand, cand, key=lambda x: x[0] * x[1])
    except Exception:
        pass
    # rebuild の途中（画面の外）では画面の大きさが分からないので、前にログイン中に分かった大きさを使う
    memo = STATE / "lock-screen.json"
    if best:
        try:
            memo.write_text(json.dumps(best))
        except OSError:
            pass
        return best
    try:
        w, h, sc = json.loads(memo.read_text())
        return float(w), float(h), float(sc)
    except Exception:
        return 1600.0, 900.0, 1.0


def lock_geometry(lw: float, lh: float) -> dict:
    """ログイン画面（shell/BootScene.qml・greeter.qml）と同じ寸法。単位は論理の px、上から"""
    ro, short = 426, min(lw, lh)
    f = short * 0.22 / ro
    g = dict(f=f, ro=ro, short=short, cx=lw / 2, cy=lh * 0.37, narrow=lw < 1600)
    g["below"] = g["cy"] + ro * f * 1.20
    g["fs"] = max(13, short * 0.016)
    g["fw"], g["fh"] = ro * f * 1.5, g["fs"] * 2.3
    return g


def make_lock_scene(boot: Path, user: str, lw: float, lh: float, sc: float) -> Image.Image:
    """SECURED の画面ロックの背景：ログイン画面と同じ（背景・上下のバー・紋章・THETA TERMINAL・USER の欄・下の警告）。
    PASSWORD の欄と時計は hyprlock が上に置く。起動の画面（theta-plymouth）の部品で、画面の実の大きさで描く"""
    g = lock_geometry(lw, lh)
    W, H = round(lw * sc), round(lh * sc)
    P = lambda v: v * sc
    bg = Image.open(boot / "bg.png").convert("RGBA")
    k = max(W / bg.width, H / bg.height)
    bg = bg.resize((max(W, round(bg.width * k)), max(H, round(bg.height * k))), Image.LANCZOS)
    im = bg.crop(((bg.width - W) // 2, (bg.height - H) // 2, (bg.width - W) // 2 + W, (bg.height - H) // 2 + H))
    ov = Image.new("RGBA", (W * 2, H * 2)); d = ImageDraw.Draw(ov)   # 線をなめらかに：2 倍で描いて縮める
    Q = lambda v: v * sc * 2
    tabW, dockW, slope = (400, 240, 26) if g["narrow"] else (520, 312, 26)
    x0, d0, by = (lw - tabW) / 2, (lw - dockW) / 2, lh - 44
    d.rectangle([0, 0, Q(lw), Q(46)], fill=(2, 6, 14, 250))
    d.rectangle([0, Q(by), Q(lw), Q(lh)], fill=(2, 6, 14, 250))
    top = [(0, 46), (x0 - slope, 46), (x0, 56), (x0 + tabW, 56), (x0 + tabW + slope, 46), (lw, 46)]
    bot = [(0, by), (d0 - slope, by), (d0, by - 10), (d0 + dockW, by - 10), (d0 + dockW + slope, by), (lw, by)]
    d.polygon([(Q(x), Q(y)) for x, y in top + [(lw, 0), (0, 0)]], fill=(4, 9, 23, 250))
    d.polygon([(Q(x), Q(y)) for x, y in bot + [(lw, lh), (0, lh)]], fill=(4, 9, 23, 250))
    d.line([(Q(x), Q(y)) for x, y in top], fill="#D9B45A", width=max(2, round(Q(1.5))))
    d.line([(Q(x), Q(y)) for x, y in bot], fill="#D9B45A", width=max(2, round(Q(1.5))))
    rt = [(0, 42), (x0 - slope - 1.5, 42), (x0 - 1.5, 52), (x0 + tabW + 1.5, 52), (x0 + tabW + slope + 1.5, 42), (lw, 42)]
    rb = [(0, by + 4), (d0 - slope - 1.5, by + 4), (d0 - 1.5, by - 6), (d0 + dockW + 1.5, by - 6), (d0 + dockW + slope + 1.5, by + 4), (lw, by + 4)]
    d.line([(Q(x), Q(y)) for x, y in rt], fill="#7E1F2C", width=max(2, round(Q(2))))
    d.line([(Q(x), Q(y)) for x, y in rb], fill="#7E1F2C", width=max(2, round(Q(2))))
    # 8 つの青い菱形（止まった形）
    for i in range(8):
        a = i * math.pi / 4
        x, y = g["cx"] + g["ro"] * g["f"] * 1.16 * math.cos(a), g["cy"] + g["ro"] * g["f"] * 1.16 * math.sin(a)
        r = 9 * 1.2 * g["f"] / 2 * 1.414
        d.polygon([(Q(x), Q(y - r)), (Q(x + r), Q(y)), (Q(x), Q(y + r)), (Q(x - r), Q(y))], fill="#4FA8E8")
    # USER の欄（名前は入れたまま。打てるのは PASSWORD だけ）
    ux, uy = g["cx"] - g["fw"] / 2, g["below"]
    ov2 = ov.resize((W, H), Image.LANCZOS)
    im.alpha_composite(ov2)
    size = round(P(1200 * g["f"]))
    for name in ("halo.png", "seal.png", "glint.png"):
        p = boot / name
        if p.exists():
            pic = Image.open(p).convert("RGBA").resize((size, size), Image.LANCZOS)
            im.alpha_composite(pic, (round(P(g["cx"]) - size / 2), round(P(g["cy"]) - size / 2)))
    title = Image.open(boot / "title.png").convert("RGBA")
    title = title.resize((round(P(title.width * g["f"])), round(P(title.height * g["f"]))), Image.LANCZOS)
    im.alpha_composite(title, (round(P(g["cx"]) - title.width / 2), round(P(g["below"]))))
    bar_y = g["below"] + title.height / sc + g["short"] * 0.018
    uy = bar_y + g["short"] * 0.012
    g["user_y"] = uy
    d = ImageDraw.Draw(im)
    box = Image.new("RGBA", (round(P(g["fw"])), round(P(g["fh"]))), (0, 0, 0, 90))
    ImageDraw.Draw(box).rectangle([0, 0, box.width - 1, box.height - 1], outline=(217, 180, 90, 102), width=max(1, round(sc)))
    im.alpha_composite(box, (round(P(ux)), round(P(uy))))
    fm = font("mono", round(P(g["fs"] * 1.05)))
    d.text((P(ux + g["fs"] * 0.7), P(uy + g["fh"] / 2)), user, font=fm, fill="#EEE6CF", anchor="lm")
    fd = font("oswald", round(P(g["fs"] * 0.9)))
    py = uy + g["fh"] + g["fs"] * 0.6
    hy = py + g["fh"] + g["fs"] * 0.9
    tr = P(3)                                   # 字の間（ログイン画面の letterSpacing 3）
    wid = lambda w: sum(fd.getlength(ch) for ch in w) + tr * (len(w) - 1)
    tri, gap = P(g["fs"] * 0.42), P(g["fs"] * 1.1)   # ▸ は Oswald に無いので三角を描く
    x = P(g["cx"]) - (wid("ENTER") + gap * 2 + tri + wid("UNLOCK")) / 2
    mid = P(hy) + fd.getbbox("E")[1] + (fd.getbbox("E")[3] - fd.getbbox("E")[1]) / 2
    for i, w in enumerate(("ENTER", "UNLOCK")):
        for ch in w:
            d.text((x, P(hy)), ch, font=fd, fill="#AEB7CC")
            x += fd.getlength(ch) + tr
        if i == 0:
            x += gap - tr
            d.polygon([(x, mid - tri / 2), (x + tri, mid), (x, mid + tri / 2)], fill="#AEB7CC")
            x += tri + gap
    note = boot / "notice.png"
    if note.exists():
        n = Image.open(note).convert("RGBA")
        n = n.resize((round(P(n.width)), round(P(n.height))), Image.LANCZOS)
        im.alpha_composite(n, (round(P(g["cx"]) - n.width / 2), round(P(lh - 44 - 18) - n.height)))
    return im


def render_hyprlock_secured(t: dict, lock_bg: Path, lw: float, lh: float, sc: float) -> str:
    """SECURED：ログイン画面と同じ並び。PASSWORD の欄はログイン画面の位置、時計は上のバーの真ん中に小さく"""
    g = lock_geometry(lw, lh)
    boot = Path(os.environ.get("THETA_LOCK_SEAL", "")).parent
    title_h = 0.0
    try:
        title_h = Image.open(boot / "title.png").height * g["f"]
    except Exception:
        pass
    uy = g["below"] + title_h + g["short"] * 0.018 + g["short"] * 0.012
    py = uy + g["fh"] + g["fs"] * 0.6
    pos_y = round((lh / 2 - (py + g["fh"] / 2)) * sc)   # hyprlock の位置・大きさは実の px（スケールを掛ける）
    return f"""# theta-theme: {t['name']}（SECURED：ログイン画面と同じ並び。背景は lock.png）
general {{
    hide_cursor = true
}}
background {{
    path = {lock_bg}
    blur_passes = 0
}}
label {{
    text = cmd[update:1000] date +%H:%M
    color = rgba(217, 180, 90, 0.75)
    font_family = {t['fonts']['display']}
    font_size = {round(15 * sc)}
    position = 0, {round(-14 * sc)}
    halign = center
    valign = top
}}
input-field {{
    size = {round(g['fw'] * sc)}, {round(g['fh'] * sc)}
    outline_thickness = {max(1, round(sc))}
    outer_color = rgba(217, 180, 90, 0.6)
    inner_color = rgba(0, 0, 0, 0.35)
    font_color = rgb(238, 230, 207)
    check_color = rgb(217, 180, 90)
    fail_color = rgb(200, 60, 70)
    font_family = {t['fonts']['mono']}
    rounding = 0
    dots_center = true
    fade_on_empty = false
    placeholder_text = <span foreground="##7884A3">PASSWORD</span>
    fail_text = ACCESS DENIED
    position = 0, {pos_y}
    halign = center
    valign = center
}}
"""


def render_hyprlock(t: dict, wallpaper: Path) -> str:
    c, f = t["colors"], t["fonts"]
    gazee = t["style"] == "gazee"
    # 起動の画面（Plymouth）と同じ金の紋章を、パネルの上に（無ければパネルだけ。パネルは紋章のぶん下げる）
    seal = os.environ.get("THETA_LOCK_SEAL", "")
    dy = -90 if seal and Path(seal).exists() else 0
    seal_block = f"""image {{
    path = {seal}
    size = 250
    rounding = 0
    border_size = 0
    position = 0, 190
    halign = center
    valign = center
}}
""" if dy else ""
    return f"""# theta-theme: {t['name']}
general {{
    hide_cursor = true
}}
background {{
    path = {wallpaper}
    blur_passes = {0 if gazee else 2}
}}
shape {{
    size = 460, 300
    color = {hypr(c['panel'])}
    rounding = {t['shape']['radius']}
    border_size = {3 if gazee else 1}
    border_color = {hypr(c['line'] if gazee else c['accent'])}
    position = 0, {dy}
    halign = center
    valign = center
}}
label {{
    text = {'ログイン' if gazee else 'AUTHORIZATION REQUIRED' if t['style'] == 'agency' else 'THETA // LOCKED'}
    color = {hypr(c['onAccent'] if gazee else c['accent'])}
    font_family = {f['display']}
    font_size = 14
    position = {'-170, ' + str(132 + dy) if gazee else '0, ' + str(110 + dy)}
    halign = center
    valign = center
}}
label {{
    text = cmd[update:1000] date +%H:%M
    color = {hypr(c['fg'])}
    font_family = {f['display']}
    font_size = 64
    position = 0, {30 + dy}
    halign = center
    valign = center
}}
input-field {{
    size = 320, 44
    outline_thickness = {2 if gazee else 1}
    outer_color = {hypr(c['line'] if gazee else c['accent'])}
    inner_color = {hypr('#FFFFFF' if gazee else c['bg'])}
    font_color = {hypr(c['fg'])}
    check_color = {hypr(c['accent2'] if gazee else c['accent'])}
    fail_color = {hypr(c['launch'])}
    rounding = {t['shape']['radius']}
    placeholder_text = パスワード
    fade_on_empty = false
    position = 0, {-70 + dy}
    halign = center
    valign = center
}}
""" + seal_block


# ---------------------------------------------------------------- 壁紙・見本


GLYPH_DIR = os.environ.get("THETA_GLYPH_DIR", "/usr/share/fonts/truetype/dejavu")


def font(name: str, size: int) -> ImageFont.ImageFont:
    """壁紙・見本の文字。θ はギリシャ文字のある DejaVu で描く（Oswald には無い）。"""
    files = {"oswald": "oswald_light.ttf", "oswald-semibold": "oswald_semibold.ttf", "mono": "share_tech_mono.ttf",
             "theta-light": "DejaVuSans-ExtraLight.ttf", "theta-bold": "DejaVuSans-Bold.ttf"}
    dirs = [GLYPH_DIR] if name.startswith("theta") else [FONTS_DIR, str(Path(__file__).resolve().parents[2] / "assets/fonts")]
    for d in dirs:
        if d and (Path(d) / files[name]).exists():
            return ImageFont.truetype(str(Path(d) / files[name]), size)
    return ImageFont.load_default(size)


def on_niri() -> bool:
    """2 つめのセッション（Niri）で動いているか"""
    return bool(os.environ.get("NIRI_SOCKET"))


def screen_size() -> tuple[int, int]:
    if on_niri():
        try:
            out = subprocess.run(["niri", "msg", "-j", "outputs"], capture_output=True, text=True, timeout=3).stdout
            sizes = []
            for o in json.loads(out).values():
                i = o.get("current_mode")
                if i is not None:
                    m = o["modes"][i]
                    sizes.append((m["width"], m["height"]))
            if sizes:
                return max(max(w for w, _ in sizes), 1280), max(max(h for _, h in sizes), 720)
        except Exception:
            pass
        return 2560, 1440
    try:
        out = subprocess.run(["hyprctl", "-j", "monitors"], capture_output=True, text=True, timeout=3).stdout
        mons = json.loads(out)
        w = max(m["width"] for m in mons)
        h = max(m["height"] for m in mons)
        return max(w, 1280), max(h, 720)
    except Exception:
        return 2560, 1440


def gradient_lut(stops: list[str]) -> list[int]:
    """色の段（上から下）を 256 段の表にする。Image.point でグレーを色に置き換える。"""
    cols = [rgb(x) for x in stops]
    lut = [[], [], []]
    for i in range(256):
        k = i / 255 * (len(cols) - 1)
        j = min(int(k), len(cols) - 2)
        f = k - j
        for ch in range(3):
            lut[ch].append(round(cols[j][ch] + (cols[j + 1][ch] - cols[j][ch]) * f))
    return lut[0] + lut[1] + lut[2]


def gold_layer(size: tuple[int, int], top: int, height: int) -> Image.Image:
    """上が明るく下が濃い金。top〜top+height に一回りの明暗がのる。"""
    w, h = size
    g = Image.linear_gradient("L").resize((1, max(height, 2)))
    full = Image.new("L", (1, h), 0)
    full.paste(g, (0, max(0, top)))
    lut = gradient_lut(["#FFF4C4", "#E9C979", "#B8923A", "#7A5A20", "#C9A24A", "#F2D98E"])
    return Image.merge("RGB", [full.point(lut[i * 256:(i + 1) * 256]) for i in range(3)]).resize(size)


def paste_gold(img: Image.Image, mask: Image.Image, box_top: int, box_h: int, shadow: int) -> None:
    """mask の形を金で塗る（下に影、縁に細い暗線）。"""
    if shadow:
        sh = mask.filter(ImageFilter.GaussianBlur(shadow))
        img.paste((0, 0, 0), (shadow // 2, shadow), sh.point(lambda v: v * 0.75))
    edge = mask.filter(ImageFilter.MaxFilter(3))
    img.paste((40, 28, 8), (0, 0), edge)
    img.paste(gold_layer(img.size, box_top, box_h), (0, 0), mask)


def find_wallpaper(name: str) -> Path | None:
    """壁紙の画像を探す：絶対パス・~、~/.config/theta/wallpapers、同梱の assets/wallpapers の順。"""
    p = Path(os.path.expanduser(name))
    if p.is_absolute():
        return p if p.exists() else None
    for d in (CONFIG / "wallpapers", ASSETS_DIR / "wallpapers"):
        if (d / name).exists():
            return d / name
    return None


def fit(img: Image.Image, size: tuple[int, int]) -> Image.Image:
    w, h = size
    k = max(w / img.width, h / img.height)
    img = img.resize((round(img.width * k), round(img.height * k)), Image.LANCZOS)
    x, y = (img.width - w) // 2, (img.height - h) // 2
    return img.crop((x, y, x + w, y + h))


def grade(img: Image.Image, g: dict) -> Image.Image:
    """明暗と粒はそのままに、色だけテーマの色（暗→明）へ寄せる。"""
    lum = img.convert("L")
    lut = gradient_lut(g.get("colors", ["#020814", "#071330", "#0C2152", "#1A4590"]))
    mapped = Image.merge("RGB", [lum.point(lut[i * 256:(i + 1) * 256]) for i in range(3)])
    return Image.blend(img.convert("RGB"), mapped, float(g.get("amount", 1.0)))


def velvet(size: tuple[int, int], colors: list[str], seed: int = 7) -> Image.Image:
    """ベルベットの下地を生成：片寄った柔らかい光、雲のようなムラ、強い周辺減光、粗い粒。"""
    import random
    random.seed(seed)
    w, h = size
    # 光と減光：左上寄りの中心から、横長に広がって端で沈む
    cx, cy, sx, sy = 0.36, 0.40, 0.62, 0.58
    sw, sh = 320, max(2, round(320 * h / w))
    small = Image.new("L", (sw, sh))
    px = small.load()
    for yy in range(sh):
        for xx in range(sw):
            dd = (((xx / sw - cx) / sx) ** 2 + ((yy / sh - cy) / sy) ** 2) ** 0.5
            px[xx, yy] = int(255 * max(0.0, 1 - dd) ** 1.35)
    lum = small.resize(size, Image.BICUBIC).filter(ImageFilter.GaussianBlur(h * 0.01))
    # ムラ：粗いノイズを何段か重ね、光に掛ける（明るい所ほどムラが見える）
    clouds = Image.new("L", size, 128)
    for div, wgt in ((160, 0.65), (60, 0.35)):
        n = Image.effect_noise((max(2, w // div), max(2, h // div)), 60).resize(size, Image.BICUBIC)
        n = n.filter(ImageFilter.GaussianBlur(h / div * 2.5))
        clouds = Image.blend(clouds, n, wgt)
    mod = clouds.point(lambda v: max(0, min(255, int(215 + (v - 128) * 1.1))))
    lum = ImageChops.multiply(lum, mod).point(lambda v: min(255, int(v * 1.2)))
    # 粒：少し大きめの粒を作って、細かい粒と混ぜる
    g1 = Image.effect_noise((int(w / 1.6), int(h / 1.6)), 70).resize(size, Image.NEAREST).filter(ImageFilter.GaussianBlur(0.7))
    g2 = Image.effect_noise(size, 50)
    grain = Image.blend(g1, g2, 0.5)
    lum = Image.blend(lum, grain, 0.14)
    # 色：暗→明の段で塗る
    lut = gradient_lut(colors)
    return Image.merge("RGB", [lum.point(lut[i * 256:(i + 1) * 256]) for i in range(3)])


def wallpaper_base(t: dict, size: tuple[int, int]) -> Image.Image:
    """紋章の下地。base に画像があればそれ（grade で色を寄せる）、なければベルベットを生成。"""
    wp = t["wallpaper"]
    g = wp.get("grade") or {}
    colors = g.get("colors", ["#020610", "#06112A", "#0D2350", "#1F4A8A", "#4F7DB8"])
    src = find_wallpaper(wp["base"]) if wp.get("base") and wp["base"] != "velvet" else None
    if src:
        img = fit(Image.open(src).convert("RGB"), size)
        return grade(img, g) if g else img
    return velvet(size, colors)


def make_seal(t: dict, size: tuple[int, int]) -> Image.Image:
    """紺のベルベットに金の紋章（SECURED）。"""
    import math
    c = t["colors"]
    w, h = size
    u = h / 1080
    base = wallpaper_base(t, size)
    img = base
    d = ImageDraw.Draw(img)
    geo = t["wallpaper"].get("seal") or {}
    live = t["wallpaper"].get("center") == "live"  # 内側は Quickshell が計器を描く
    cx, cy = w / 2, h * float(geo.get("cy", 0.52))
    R = h * float(geo.get("r", 0.33))

    # 青い光の輪（紋章の周り）
    glow = Image.new("L", size, 0)
    gd = ImageDraw.Draw(glow)
    for k, a in [(1.32, 70), (1.18, 90), (1.08, 120)]:
        r = R * k
        gd.ellipse([cx - r, cy - r, cx + r, cy + r], outline=a, width=max(1, int(2 * u)))
    img.paste(rgb(c["accent2"]), (0, 0), glow.filter(ImageFilter.GaussianBlur(3 * u)))
    img.paste(rgb("#BFE3FF"), (0, 0), glow.point(lambda v: v // 2))
    # 輪の上の小さな菱形の目印
    for ang in range(0, 360, 45):
        r = R * 1.18
        x, y = cx + r * math.cos(math.radians(ang)), cy + r * math.sin(math.radians(ang))
        q = 6 * u
        d.polygon([(x, y - q), (x + q, y), (x, y + q), (x - q, y)], fill=rgb(c["accent2"]))

    # 外輪のギザギザ（ロゼット）
    mask = Image.new("L", size, 0)
    md = ImageDraw.Draw(mask)
    n = 72
    pts = []
    for i in range(n * 2):
        r = R if i % 2 == 0 else R * 0.955
        a = math.pi * i / n
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    md.polygon(pts, fill=255)
    paste_gold(img, mask, int(cy - R), int(2 * R), int(18 * u))

    # 文字の帯（濃紺）と金の細線
    d = ImageDraw.Draw(img)
    r1, r2 = R * 0.91, R * 0.70
    d.ellipse([cx - r1, cy - r1, cx + r1, cy + r1], fill=rgb("#0A1838"))
    for r in (r1 - 6 * u, r2 + 5 * u):
        d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=rgb(c["accent"]), width=max(1, int(3 * u)))

    # 帯に沿った文字
    ring = (t["wallpaper"].get("ring") or "THETA  ·  ").upper()
    fnt = font("oswald-semibold", int(R * 0.115))
    tmask = Image.new("L", size, 0)
    rt = (r1 + r2) / 2
    total = sum(fnt.getlength(ch) for ch in ring) * 1.08
    circ = 2 * math.pi * rt
    reps = max(1, round(circ / total))
    text = ring * reps
    scale = circ / (sum(fnt.getlength(ch) for ch in text) * 1.08)
    ang = -90.0
    for ch in text:
        cw = fnt.getlength(ch) * 1.08 * scale
        mid = ang + math.degrees(cw / 2 / rt)
        if ch.strip():
            gl = Image.new("L", (int(R * 0.2), int(R * 0.2)), 0)
            ImageDraw.Draw(gl).text((gl.width / 2, gl.height / 2), ch, font=fnt, fill=255, anchor="mm")
            gl = gl.rotate(-(mid + 90), resample=Image.BICUBIC)
            x = cx + rt * math.cos(math.radians(mid)) - gl.width / 2
            y = cy + rt * math.sin(math.radians(mid)) - gl.height / 2
            tmask.paste(gl, (int(x), int(y)), gl)
        ang += math.degrees(cw / rt)
    paste_gold(img, tmask, int(cy - R), int(2 * R), 0)

    # 内盤：深い青の円と同心円の光
    disk = Image.new("L", size, 0)
    r = r2 - 4 * u
    ImageDraw.Draw(disk).ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)
    inner = Image.radial_gradient("L").resize((int(2 * r), int(2 * r)))
    inner = Image.merge("RGB", [inner.point(gradient_lut(["#2C6FC0", "#123A80", "#0A1E4A", "#06122E"])[i * 256:(i + 1) * 256])
                                for i in range(3)])
    layer = Image.new("RGB", size)
    layer.paste(inner, (int(cx - r), int(cy - r)))
    img.paste(layer, (0, 0), disk)
    if live:
        # 計器の文字が読めるよう、内盤を少し沈める
        img.paste((2, 8, 24), (0, 0), disk.point(lambda v: v * 0.45))
        return img
    rings = Image.new("L", size, 0)
    rd = ImageDraw.Draw(rings)
    for k in range(6, 0, -1):
        rr = r * k / 6.6
        rd.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], outline=60 + k * 12, width=max(1, int(1.5 * u)))
    img.paste(rgb("#7CC2F2"), (0, 0), rings.filter(ImageFilter.GaussianBlur(1.2 * u)))

    # 中央の θ と THETA
    cm = Image.new("L", size, 0)
    ImageDraw.Draw(cm).text((cx, cy - r * 0.16), "θ", font=font("theta-bold", int(r * 1.05)), fill=255, anchor="mm")
    ImageDraw.Draw(cm).text((cx, cy + r * 0.58), "THETA", font=font("oswald-semibold", int(r * 0.30)), fill=255, anchor="mm")
    paste_gold(img, cm, int(cy - r * 0.8), int(r * 1.7), int(14 * u))
    return img


def make_wallpaper(t: dict, size: tuple[int, int]) -> Image.Image:
    c = t["colors"]
    w, h = size
    kind = t["wallpaper"]["kind"]
    if kind == "image" and t["wallpaper"].get("path"):
        img = Image.open(os.path.expanduser(t["wallpaper"]["path"])).convert("RGB")
        return img.resize(size)
    img = Image.new("RGB", size, rgb(c["bg"]))
    d = ImageDraw.Draw(img)
    u = max(1, h // 1080)
    if kind == "hud":
        grid = mix(c["bg"], c["fg"], 0.045)
        major = mix(c["bg"], c["fg"], 0.09)
        step = 48 * u
        for x in range(0, w, step):
            d.line([(x, 0), (x, h)], fill=rgb(major if (x // step) % 4 == 0 else grid), width=1)
        for y in range(0, h, step):
            d.line([(0, y), (w, y)], fill=rgb(major if (y // step) % 4 == 0 else grid), width=1)
        # 四隅の照準
        m, L = 60 * u, 70 * u
        for (x, y, sx, sy) in [(m, m, 1, 1), (w - m, m, -1, 1), (m, h - m, 1, -1), (w - m, h - m, -1, -1)]:
            d.line([(x, y), (x + sx * L, y)], fill=rgb(c["accent"]), width=2 * u)
            d.line([(x, y), (x, y + sy * L)], fill=rgb(c["accent"]), width=2 * u)
        # 銘板（大きな θ と THETA OS の文字は置かない。うるさいので）
        d.text((m + 32 * u, h - m - 44 * u), f"// NIX  ·  THEME {t['label']}  ·  SYS NOMINAL",
               font=font("mono", 22 * u), fill=rgb(c["accent"]))
        ys = h * 0.30
        for i in range(12):
            ww = (40 + (i * 37) % 160) * u
            d.rectangle([w - m - ww, ys + i * 14 * u, w - m, ys + i * 14 * u + 4 * u],
                        fill=rgb(mix(c["bg"], c["accent"], 0.25 if i % 3 else 0.6)))
    elif kind == "velvet":
        return wallpaper_base(t, size)
    elif kind == "seal":
        return make_seal(t, size)
    elif kind == "desk":
        # 青い机：ごく薄い市松でブラウン管の気配、中央に大きな θ のロゴ
        dark = rgb(mix(c["bg"], "#000000", 0.035))
        for y in range(0, h, 4 * u):
            for x in range((y // (4 * u)) % 2 * 4 * u, w, 8 * u):
                d.rectangle([x, y, x + 4 * u - 1, y + 4 * u - 1], fill=dark)
        cx, cy = w // 2, int(h * 0.46)
        r = 150 * u
        sh = Image.new("L", size, 0)
        ImageDraw.Draw(sh).ellipse([cx - r + 14 * u, cy - r + 14 * u, cx + r + 14 * u, cy + r + 14 * u], fill=90)
        img.paste((0, 0, 0), mask=sh.filter(ImageFilter.GaussianBlur(10 * u)))
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=rgb(c["accent"]), outline=rgb("#1A1A1A"), width=6 * u)
        d.ellipse([cx - r + 18 * u, cy - r + 14 * u, cx + r - 60 * u, cy - 20 * u], fill=rgb(mix(c["accent"], "#FFFFFF", 0.45)))
        d.text((cx, cy + 8 * u), "θ", font=font("theta-bold", 200 * u), fill=rgb("#1A1A1A"), anchor="mm")
        d.text((cx, cy + r + 70 * u), "Theta OS", font=font("oswald-semibold", 64 * u), fill=rgb("#FFFFFF"), anchor="mm",
               stroke_width=4 * u, stroke_fill=rgb("#1A1A1A"))
    else:
        cols = t["wallpaper"].get("colors") or [c["bg"], mix(c["bg"], c["accent"], 0.25)]
        top, bot = rgb(cols[0]), rgb(cols[-1])
        for y in range(h):
            k = y / max(h - 1, 1)
            d.line([(0, y), (w, y)], fill=tuple(round(top[i] + (bot[i] - top[i]) * k) for i in range(3)))
    return img


def make_preview(t: dict, wallpaper: Image.Image) -> Image.Image:
    """テーマを選ぶ画面に出す見本（バー・窓・ランチャーの雰囲気）。"""
    W, H = 480, 270
    c = t["colors"]
    img = wallpaper.resize((W, H)).convert("RGB")
    d = ImageDraw.Draw(img)
    gazee = t["style"] == "gazee"
    bar_h = 20
    by = H - bar_h if t["bar"]["position"] == "bottom" else 0
    d.rectangle([0, by, W, by + bar_h], fill=rgb(c["panel"] if gazee else c["bg"]))
    if gazee:
        d.line([(0, by), (W, by)], fill=rgb(c["highlight"]), width=2)
        d.rectangle([4, by + 3, 52, by + bar_h - 3], fill=rgb(c["accent"]), outline=rgb(c["line"]))
        d.text((10, by + 4), "θ Theta", font=font("theta-bold", 10), fill=rgb(c["onAccent"]))
        d.rectangle([W - 54, by + 3, W - 4, by + bar_h - 3], fill=rgb(c["raised"]), outline=rgb(c["line"]))
        d.text((W - 44, by + 4), "12:34", font=font("mono", 11), fill=rgb(c["fg"]))
    else:
        d.line([(0, by + bar_h), (W, by + bar_h)], fill=rgb(c["line"]))
        d.rectangle([0, by, 20, by + bar_h], fill=rgb(c["accent"]))
        d.text((10, by + 10), "θ", font=font("theta-bold", 13), fill=rgb(c["onAccent"]), anchor="mm")
        d.text((28, by + 4), "01 02 03", font=font("mono", 11), fill=rgb(c["accent"]))
        d.text((W // 2, by + 10), "12:34", font=font("oswald", 14), fill=rgb(c["fg"]), anchor="mm")
        d.text((W - 110, by + 4), "CPU 12 MEM 34", font=font("mono", 10), fill=rgb(c["muted"]))
    # 窓 2 枚
    top = 34 if by == 0 else 14
    r = t["shape"]["radius"]
    for (x0, y0, x1, y1, act) in [(16, top, 236, H - 40, False), (248, top, W - 16, H - 40, True)]:
        if gazee:
            d.rectangle([x0 + 5, y0 + 5, x1 + 5, y1 + 5], fill=(0, 0, 0))
            d.rectangle([x0, y0, x1, y1], fill=rgb(c["panel"]), outline=rgb(c["line"]), width=2)
            d.line([(x0 + 2, y0 + 2), (x1 - 2, y0 + 2)], fill=rgb(c["highlight"]), width=2)
            d.line([(x0 + 2, y0 + 2), (x0 + 2, y1 - 2)], fill=rgb(c["highlight"]), width=2)
            d.rectangle([x0 + 6, y0 + 6, x0 + 70, y0 + 22], fill=rgb(c["accent"]), outline=rgb(c["line"]))
            d.text((x0 + 12, y0 + 7), "Window", font=font("oswald-semibold", 11), fill=rgb(c["onAccent"]))
            for i in range(5):
                d.rectangle([x0 + 12, y0 + 32 + i * 16, x1 - 12 - (i * 23) % 60, y0 + 40 + i * 16],
                            fill=rgb([c["accent2"], c["accent3"], c["launch"], c["muted"], c["accent2"]][i]))
        else:
            d.rounded_rectangle([x0, y0, x1, y1], radius=r, fill=rgb(c["panel"]),
                                outline=rgb(c["accent"] if act else c["line"]), width=1)
            d.text((x0 + 10, y0 + 8), "SYS // LOG" if act else "FILES", font=font("oswald", 13),
                   fill=rgb(c["accent"] if act else c["muted"]))
            for i in range(6):
                d.line([(x0 + 10, y0 + 34 + i * 14), (x1 - 10 - (i * 31) % 80, y0 + 34 + i * 14)],
                       fill=rgb(c["line"] if i % 2 else c["faint"]), width=3)
    d.text((14, H - 30 if by == 0 else H - 50), t["label"], font=font("oswald-semibold", 20),
           fill=rgb(c["onAccent"] if gazee else c["accent"]),
           stroke_width=2 if gazee else 0, stroke_fill=rgb(c["accent"]) if gazee else None)
    return img


# ---------------------------------------------------------------- アプリの色（VS Code・fcitx5・端末の道具・mpv など）


def ansi(t: dict, i: int) -> str:
    a = t["terminal"].get("ansi") or []
    return a[i] if i < len(a) else t["colors"]["fg"]


def render_vscode_colors(t: dict) -> dict:
    """VS Code の workbench.colorCustomizations と editor.tokenColorCustomizations。"""
    c = t["colors"]
    gold, bg, panel, raised, fg, muted, faint, line = (c["accent"], c["bg"], c["panel"], c["raised"],
                                                       c["fg"], c["muted"], c["faint"], c["line"])
    on = c["onAccent"]
    wb = {
        "editor.background": bg, "editor.foreground": fg,
        "editorLineNumber.foreground": faint, "editorLineNumber.activeForeground": gold,
        "editorCursor.foreground": gold, "editor.selectionBackground": mix(bg, gold, 0.28),
        "editor.lineHighlightBackground": mix(bg, fg, 0.05), "editorIndentGuide.background1": mix(bg, fg, 0.08),
        "editorWhitespace.foreground": mix(bg, fg, 0.15), "editorBracketMatch.border": gold,
        "editorGroupHeader.tabsBackground": panel, "editorGroup.border": line,
        "tab.activeBackground": bg, "tab.activeForeground": fg, "tab.activeBorderTop": gold,
        "tab.inactiveBackground": panel, "tab.inactiveForeground": muted, "tab.border": panel,
        "sideBar.background": panel, "sideBar.foreground": fg, "sideBarTitle.foreground": gold,
        "sideBarSectionHeader.background": raised, "sideBarSectionHeader.foreground": gold,
        "activityBar.background": mix(bg, "#000000", 0.2), "activityBar.foreground": gold,
        "activityBar.inactiveForeground": faint, "activityBarBadge.background": gold, "activityBarBadge.foreground": on,
        "activityBar.activeBorder": gold,
        "titleBar.activeBackground": mix(bg, "#000000", 0.2), "titleBar.activeForeground": gold,
        "titleBar.inactiveBackground": mix(bg, "#000000", 0.3), "titleBar.inactiveForeground": faint,
        "statusBar.background": raised, "statusBar.foreground": fg, "statusBar.border": line,
        "statusBarItem.remoteBackground": gold, "statusBarItem.remoteForeground": on,
        "panel.background": panel, "panel.border": line, "panelTitle.activeForeground": gold, "panelTitle.activeBorder": gold,
        "terminal.background": t["terminal"]["background"], "terminal.foreground": t["terminal"]["foreground"],
        "terminalCursor.foreground": t["terminal"]["cursor"],
        "input.background": bg, "input.border": line, "input.foreground": fg, "focusBorder": gold,
        "button.background": gold, "button.foreground": on, "button.hoverBackground": mix(gold, "#FFFFFF", 0.15),
        "badge.background": gold, "badge.foreground": on,
        "list.activeSelectionBackground": raised, "list.activeSelectionForeground": gold,
        "list.hoverBackground": mix(panel, fg, 0.06), "list.inactiveSelectionBackground": mix(panel, fg, 0.08),
        "list.highlightForeground": gold,
        "dropdown.background": panel, "dropdown.border": line, "menu.background": panel, "menu.foreground": fg,
        "menu.selectionBackground": raised, "menu.selectionForeground": gold,
        "quickInput.background": panel, "widget.shadow": "#00000080", "editorWidget.background": panel,
        "scrollbarSlider.background": mix(bg, fg, 0.12) + "80", "progressBar.background": gold,
        "textLink.foreground": gold, "textLink.activeForeground": c["highlight"],
        "gitDecoration.modifiedResourceForeground": c["accent2"], "gitDecoration.untrackedResourceForeground": ansi(t, 2),
        "gitDecoration.deletedResourceForeground": c["launch"],
    }
    tokens = {"textMateRules": [
        {"scope": ["comment", "punctuation.definition.comment"], "settings": {"foreground": faint, "fontStyle": "italic"}},
        {"scope": ["keyword", "storage", "storage.type"], "settings": {"foreground": gold}},
        {"scope": ["string", "string.quoted"], "settings": {"foreground": ansi(t, 2)}},
        {"scope": ["constant.numeric", "constant.language", "constant.character"], "settings": {"foreground": ansi(t, 3)}},
        {"scope": ["entity.name.function", "support.function"], "settings": {"foreground": c["accent2"]}},
        {"scope": ["entity.name.type", "entity.name.class", "support.type", "support.class"], "settings": {"foreground": ansi(t, 6)}},
        {"scope": ["variable", "variable.other"], "settings": {"foreground": fg}},
        {"scope": ["variable.parameter"], "settings": {"foreground": muted}},
        {"scope": ["entity.name.tag"], "settings": {"foreground": gold}},
        {"scope": ["entity.other.attribute-name"], "settings": {"foreground": c["accent2"]}},
        {"scope": ["invalid"], "settings": {"foreground": c["launch"]}},
    ]}
    return {"workbench.colorCustomizations": wb, "editor.tokenColorCustomizations": tokens,
            "editor.fontFamily": f"'{t['fonts']['terminal']}', 'Noto Sans Mono CJK JP', monospace",
            "workbench.colorTheme": "Default Dark Modern" if t["mode"] == "dark" else "Default Light Modern"}


def strip_jsonc(text: str) -> str:
    """VS Code の settings.json（JSONC）のコメントと末尾のカンマを外す。文字列の中は触らない。"""
    out, i, n, in_str = [], 0, len(text), False
    while i < n:
        ch = text[i]
        if in_str:
            out.append(ch)
            if ch == "\\" and i + 1 < n:
                out.append(text[i + 1]); i += 2; continue
            if ch == '"':
                in_str = False
            i += 1
        elif ch == '"':
            in_str = True; out.append(ch); i += 1
        elif text.startswith("//", i):
            j = text.find("\n", i); i = n if j < 0 else j
        elif text.startswith("/*", i):
            j = text.find("*/", i + 2); i = n if j < 0 else j + 2
        else:
            out.append(ch); i += 1
    s = "".join(out)
    import re
    return re.sub(r",(\s*[}\]])", r"\1", s)


def apply_vscode(t: dict) -> None:
    """VS Code（と Code - OSS／VSCodium）の settings.json に色を書き込む。ほかの設定は残す。開いていても即反映。"""
    for d in ("Code", "Code - OSS", "VSCodium"):
        p = HOME / ".config" / d / "User" / "settings.json"
        if d != "Code" and not p.parent.exists():
            continue
        try:
            cur = json.loads(strip_jsonc(p.read_text())) if p.exists() and p.read_text().strip() else {}
        except (OSError, json.JSONDecodeError):
            print(f"{p} を読めないので VS Code の色は変えません", file=sys.stderr)
            continue
        cur.update(render_vscode_colors(t))
        p.parent.mkdir(parents=True, exist_ok=True)
        tmp = p.with_suffix(".theta.tmp")
        tmp.write_text(json.dumps(cur, ensure_ascii=False, indent=2))
        tmp.replace(p)


def render_fcitx5(t: dict) -> str:
    """日本語入力（fcitx5）の候補ウィンドウ。画像を使わず色だけで描く。"""
    c = t["colors"]
    gazee = t["style"] == "gazee"
    border = c["line"] if gazee else c["accent"]
    hi_bg = c["accent2"] if gazee else c["accent"]
    hi_fg = "#FFFFFF" if gazee else c["onAccent"]
    return f"""[Metadata]
Name=Theta
Version=1
Author=theta-theme
Description=Theta OS {t['label']}
ScaleWithDPI=True

[InputPanel]
NormalColor={c['fg']}
HighlightCandidateColor={hi_fg}
HighlightColor={hi_fg}
HighlightBackgroundColor={hi_bg}
Spacing=4

[InputPanel/TextMargin]
Left=8
Right=8
Top=6
Bottom=6

[InputPanel/Background]
Color={c['panel']}
BorderColor={border}
BorderWidth={3 if gazee else 2}

[InputPanel/Background/Margin]
Left=3
Right=3
Top=3
Bottom=3

[InputPanel/Highlight]
Color={hi_bg}

[InputPanel/Highlight/Margin]
Left=8
Right=8
Top=5
Bottom=5

[Menu]
NormalColor={c['fg']}
HighlightCandidateColor={hi_fg}
Spacing=3

[Menu/Background]
Color={c['panel']}
BorderColor={border}
BorderWidth=2

[Menu/Background/Margin]
Left=2
Right=2
Top=2
Bottom=2

[Menu/Highlight]
Color={hi_bg}

[Menu/Separator]
Color={c['line']}

[Menu/TextMargin]
Left=8
Right=8
Top=5
Bottom=5
"""


def render_starship(t: dict) -> str:
    """プロンプト（starship）。色はテーマから。"""
    c = t["colors"]
    gold, fg, muted = c["accent"], c["fg"], c["muted"]
    return f"""# theta-theme: {t['name']}
add_newline = false
format = "$username$hostname$directory$git_branch$git_status$nix_shell$cmd_duration$line_break$character"

[character]
success_symbol = "[θ](bold {gold})"
error_symbol = "[θ](bold {c['launch']})"

[directory]
style = "bold {c['accent2']}"
truncation_length = 4

[git_branch]
symbol = " "
style = "{gold}"

[git_status]
style = "{c['launch']}"

[nix_shell]
symbol = " "
style = "{muted}"
format = "[$symbol$state]($style) "

[cmd_duration]
style = "{muted}"
format = "[$duration]($style) "

[username]
style_user = "{fg}"
format = "[$user]($style)"

[hostname]
style = "{gold}"
format = "[@$hostname]($style) "
"""


def render_fzf(t: dict) -> str:
    c = t["colors"]
    return (f"--color=bg+:{c['raised']},bg:-1,fg:{c['fg']},fg+:{c['highlight']},hl:{c['accent']},hl+:{c['accent']}"
            f",info:{c['muted']},prompt:{c['accent']},pointer:{c['accent']},marker:{c['accent2']},spinner:{c['accent']}"
            f",header:{c['accent2']},border:{c['line']},gutter:-1\n--border=rounded --prompt='θ ' --pointer='▶'\n")


def render_btop(t: dict) -> str:
    c = t["colors"]
    return f"""# theta-theme: {t['name']}
theme[main_bg]="{c['bg']}"
theme[main_fg]="{c['fg']}"
theme[title]="{c['accent']}"
theme[hi_fg]="{c['accent']}"
theme[selected_bg]="{c['raised']}"
theme[selected_fg]="{c['highlight']}"
theme[inactive_fg]="{c['faint']}"
theme[graph_text]="{c['muted']}"
theme[meter_bg]="{c['raised']}"
theme[proc_misc]="{c['accent2']}"
theme[cpu_box]="{c['accent']}"
theme[mem_box]="{c['accent']}"
theme[net_box]="{c['accent']}"
theme[proc_box]="{c['accent']}"
theme[div_line]="{c['line']}"
theme[temp_start]="{c['accent2']}"
theme[temp_mid]="{c['accent']}"
theme[temp_end]="{c['launch']}"
theme[cpu_start]="{c['accent2']}"
theme[cpu_mid]="{c['accent']}"
theme[cpu_end]="{c['launch']}"
theme[free_start]="{c['accent2']}"
theme[free_mid]="{c['accent']}"
theme[free_end]="{c['highlight']}"
theme[cached_start]="{c['accent2']}"
theme[cached_mid]="{c['accent']}"
theme[cached_end]="{c['highlight']}"
theme[available_start]="{c['accent2']}"
theme[available_mid]="{c['accent']}"
theme[available_end]="{c['highlight']}"
theme[used_start]="{c['accent2']}"
theme[used_mid]="{c['accent']}"
theme[used_end]="{c['launch']}"
theme[download_start]="{c['accent2']}"
theme[download_mid]="{c['accent']}"
theme[download_end]="{c['highlight']}"
theme[upload_start]="{c['accent2']}"
theme[upload_mid]="{c['accent']}"
theme[upload_end]="{c['highlight']}"
theme[process_start]="{c['accent2']}"
theme[process_mid]="{c['accent']}"
theme[process_end]="{c['launch']}"
"""


def render_vim(t: dict) -> str:
    """vim の配色（GUI 色で。termguicolors を有効にして使う）。"""
    c = t["colors"]
    bg = t["terminal"]["background"]
    groups = {
        "Normal": (c["fg"], bg, ""), "LineNr": (c["faint"], bg, ""), "CursorLineNr": (c["accent"], bg, "bold"),
        "CursorLine": ("NONE", mix(bg, c["fg"], 0.05), "NONE"), "Visual": ("NONE", mix(bg, c["accent"], 0.28), ""),
        "Comment": (c["faint"], "NONE", "italic"), "Statement": (c["accent"], "NONE", ""), "Keyword": (c["accent"], "NONE", ""),
        "String": (ansi(t, 2), "NONE", ""), "Constant": (ansi(t, 3), "NONE", ""), "Number": (ansi(t, 3), "NONE", ""),
        "Function": (c["accent2"], "NONE", ""), "Identifier": (c["fg"], "NONE", ""), "Type": (ansi(t, 6), "NONE", ""),
        "PreProc": (c["accent2"], "NONE", ""), "Special": (c["accent"], "NONE", ""), "Error": (c["launch"], "NONE", "bold"),
        "Todo": (c["onAccent"], c["accent"], "bold"), "Search": (c["onAccent"], c["accent"], ""),
        "IncSearch": (c["onAccent"], c["highlight"], ""), "MatchParen": (c["accent"], "NONE", "bold,underline"),
        "StatusLine": (c["onAccent"], c["accent"], "bold"), "StatusLineNC": (c["muted"], c["raised"], "NONE"),
        "VertSplit": (c["line"], bg, "NONE"), "Pmenu": (c["fg"], c["panel"], ""), "PmenuSel": (c["onAccent"], c["accent"], ""),
        "TabLine": (c["muted"], c["panel"], "NONE"), "TabLineSel": (c["onAccent"], c["accent"], "bold"),
        "TabLineFill": ("NONE", c["panel"], "NONE"), "NonText": (mix(bg, c["fg"], 0.2), "NONE", ""),
        "SignColumn": ("NONE", bg, ""), "Directory": (c["accent2"], "NONE", ""), "Title": (c["accent"], "NONE", "bold"),
        "DiffAdd": ("NONE", mix(bg, ansi(t, 2), 0.25), ""), "DiffDelete": ("NONE", mix(bg, c["launch"], 0.25), ""),
        "DiffChange": ("NONE", mix(bg, c["accent2"], 0.2), ""),
    }
    out = [f'" theta-theme: {t["name"]}', "hi clear", "if exists('syntax_on') | syntax reset | endif",
           "set termguicolors", f"set background={'dark' if t['mode'] == 'dark' else 'light'}", "let g:colors_name = 'theta'"]
    for g, (fgc, bgc, attr) in groups.items():
        line = f"hi {g} guifg={fgc} guibg={bgc}"
        if attr:
            line += f" gui={attr} cterm={attr}"
        out.append(line)
    return "\n".join(out) + "\n"


def render_mpv(t: dict) -> str:
    c = t["colors"]
    return (f"# theta-theme: {t['name']}\nosd-font='{t['fonts']['display']}'\nosd-font-size=40\n"
            f"osd-color='{c['fg']}'\nosd-border-color='{c['bg']}'\nosd-border-size=2\nosd-bar-align-y=0.9\n"
            f"osd-back-color='#00000000'\nbackground-color='{c['bg']}'\n")


def render_imv(t: dict) -> str:
    c = t["colors"]
    return (f"# theta-theme: {t['name']}\n[options]\nbackground={hx(c['bg'])}\noverlay_font={t['fonts']['mono']}:12\n"
            f"overlay_text_color={hx(c['fg'])}\noverlay_background_color={hx(c['panel'])}\noverlay_background_alpha=cc\n")


def render_foot(t: dict) -> str:
    term = t["terminal"]
    names = [f"regular{i}" for i in range(8)] + [f"bright{i}" for i in range(8)]
    lines = [f"# theta-theme: {t['name']}", "[main]", f"font={t['fonts']['terminal']}:size=12", "pad=12x12",
             "[colors-dark]", f"background={hx(glass(t, term['background'])[0])}", f"alpha={glass(t, term['background'])[1]}",
             f"foreground={hx(term['foreground'])}",
             f"selection-background={hx(term['selection_background'])}", f"selection-foreground={hx(term['selection_foreground'])}",
             f"cursor={hx(term['background'])} {hx(term['cursor'])}"]
    lines += [f"{n}={hx(v)}" for n, v in zip(names, term.get("ansi", []))]
    return "\n".join(lines) + "\n"


def render_sway(t: dict) -> str:
    """予備の Sway セッション（Hyper-V など）の窓の色と壁紙。"""
    c = t["colors"]
    act = c["line"] if t["style"] == "gazee" else c["accent"]
    return (f"# theta-theme: {t['name']}\n"
            f"client.focused {act} {c['raised']} {c['fg']} {c['accent2']} {act}\n"
            f"client.focused_inactive {c['line']} {c['panel']} {c['muted']} {c['line']} {c['line']}\n"
            f"client.unfocused {c['line']} {c['panel']} {c['faint']} {c['line']} {c['line']}\n"
            f"client.urgent {c['launch']} {c['launch']} {c['fg']} {c['launch']} {c['launch']}\n"
            f"default_border pixel {max(1, t['shape']['border'])}\n"
            f"gaps inner {t['shape']['gaps_in'] * 2}\ngaps outer {t['shape']['gaps_out']}\n")


def accent_name(t: dict) -> str:
    """GNOME の「アクセントカラー」（名前で選ぶ）に一番近いもの。libadwaita のアプリが使う。"""
    table = {"blue": "#3584E4", "teal": "#2190A4", "green": "#3A944A", "yellow": "#C88800", "orange": "#ED5B00",
             "red": "#E62D42", "pink": "#D56199", "purple": "#9141AC", "slate": "#6F8396"}
    a = rgb(t["colors"]["accent"])
    return min(table, key=lambda k: sum((x - y) ** 2 for x, y in zip(a, rgb(table[k]))))


def render_yazi(t: dict) -> str:
    """ファイラー Yazi の配色（~/.config/yazi/theme.toml から current/yazi.toml を指す）"""
    c, a = t["colors"], t["terminal"].get("ansi", [])
    ac = c["accent2"] if t["style"] == "gazee" else c["accent"]
    on = c["onAccent"]
    ansi = lambda i, d: a[i] if len(a) > i else d
    q = lambda **kw: "{ " + ", ".join(f'{k} = "{v}"' if isinstance(v, str) else f"{k} = {str(v).lower()}" for k, v in kw.items()) + " }"
    return f"""# theta-theme: {t['name']}
[mgr]
cwd = {q(fg=ac, bold=True)}
find_keyword  = {q(fg=ac, bold=True, underline=True)}
find_position = {q(fg=c['highlight'], bold=True)}
marker_copied   = {q(fg=ansi(2, ac), bg=ansi(2, ac))}
marker_cut      = {q(fg=ansi(1, ac), bg=ansi(1, ac))}
marker_marked   = {q(fg=ansi(6, ac), bg=ansi(6, ac))}
marker_selected = {q(fg=ac, bg=ac)}
count_copied   = {q(fg=on, bg=ansi(2, ac))}
count_cut      = {q(fg=on, bg=ansi(1, ac))}
count_selected = {q(fg=on, bg=ac)}
border_style  = {q(fg=c['line'])}

[tabs]
active   = {q(fg=on, bg=ac, bold=True)}
inactive = {q(fg=c['muted'])}

[mode]
normal_main = {q(fg=on, bg=ac, bold=True)}
normal_alt  = {q(fg=ac)}
select_main = {q(fg=on, bg=ansi(6, ac), bold=True)}
select_alt  = {q(fg=ansi(6, ac))}
unset_main  = {q(fg=on, bg=ansi(1, ac), bold=True)}
unset_alt   = {q(fg=ansi(1, ac))}

[indicator]
parent  = {q(fg=on, bg=c['muted'])}
current = {q(fg=on, bg=ac, bold=True)}
preview = {q(underline=True)}

[status]
perm_sep   = {q(fg=c['faint'])}
perm_type  = {q(fg=ac)}
perm_read  = {q(fg=ansi(3, ac))}
perm_write = {q(fg=ansi(1, ac))}
perm_exec  = {q(fg=ansi(2, ac))}
progress_label  = {q(bold=True)}
progress_normal = {q(fg=ac)}
progress_error  = {q(fg=ansi(1, ac))}

[filetype]
rules = [
  {{ mime = "**/image/*", fg = "{ansi(6, ac)}" }},
  {{ mime = "**/{{audio,video}}/*", fg = "{ansi(5, ac)}" }},
  {{ mime = "**/application/{{zip,rar,7z*,tar,gzip,xz,zstd,bzip*,lzma}}", fg = "{ansi(1, ac)}" }},
  {{ mime = "**/application/{{pdf,doc,rtf}}", fg = "{ansi(3, ac)}" }},
  {{ url = "*", is = "exec", fg = "{ansi(2, ac)}" }},
  {{ url = "*/", fg = "{ac}", bold = true }},
]
"""


def render_glassy(t: dict, out: Path) -> None:
    """透け具合で変わるものだけを書き直す（壁紙などは作り直さない）"""
    (out / "kitty.conf").write_text(render_kitty(t))
    (out / "ghostty.conf").write_text(render_ghostty(t))
    (out / "rofi.rasi").write_text(render_rofi(t))
    (out / "mako.conf").write_text(render_mako(t))
    (out / "gtk.css").write_text(render_gtk_css(t))
    (out / "foot.ini").write_text(render_foot(t))


def set_opacity(value: str) -> None:
    """theta-theme opacity 80（%）／menu（選ぶ）／reset（テーマのまま）"""
    name = current_name()
    t0 = load_themes().get(name)
    if not t0:
        return
    if value == "menu":
        cur = with_opacity(t0)["opacity"]
        choices = {f"{'● ' if abs(cur * 100 - p) < 3 else '   '}{p} %" + ("（透けない）" if p == 100 else ""): str(p)
                   for p in (100, 90, 85, 80, 75, 70, 60)}
        choices["   テーマのまま"] = "reset"
        picked = rofi_select([(k, "") for k in choices], "透け具合")
        if not picked or picked not in choices:
            return
        value = choices[picked]
    ops = dict(prefs().get("opacity") or {})
    if value == "reset":
        ops.pop(name, None)
    else:
        try:
            ops[name] = max(50, min(100, int(str(value).rstrip("%")))) / 100
        except ValueError:
            sys.exit("theta-theme opacity 60〜100 か menu・reset")
    set_pref("opacity", ops)
    t = with_opacity(t0)
    out = STATE / "current"
    render_glassy(t, out)
    write_shell_state(t, out.resolve())
    run("pkill", "-USR1", "-x", "kitty")
    run("pkill", "-USR2", "-x", "ghostty")
    if running("mako"):
        run("makoctl", "reload")
    shell_reload()
    run("notify-send", "-a", "Theta", "透け具合", f"{round(t['opacity'] * 100)} %（開いている GTK のアプリは開き直すと変わります）")


def set_live(mode: str) -> None:
    """動く壁紙と音のグラフ（SECURED）の入・切。電池・全画面・VM では入にしていても止まる"""
    on = prefs().get("live", True) is not False
    on = (not on) if mode == "toggle" else mode == "on"
    set_pref("live", on)
    t0 = load_themes().get(current_name())
    if t0:
        write_shell_state(with_opacity(t0), (STATE / "current").resolve())
        shell_reload()
    run("notify-send", "-a", "Theta", "動く壁紙", "入れました（電源につないでいるときだけ動きます）" if on else "止めました")


def write_app_themes(t: dict, out: Path) -> None:
    """各アプリ用の書き出し（current の中に置き、アプリの設定から読む）。"""
    (out / "fcitx5-theme.conf").write_text(render_fcitx5(t))
    (out / "starship.toml").write_text(render_starship(t))
    (out / "fzf.opts").write_text(render_fzf(t))
    (out / "btop.theme").write_text(render_btop(t))
    (out / "vim.vim").write_text(render_vim(t))
    (out / "mpv.conf").write_text(render_mpv(t))
    (out / "imv.conf").write_text(render_imv(t))
    (out / "foot.ini").write_text(render_foot(t))
    (out / "yazi.toml").write_text(render_yazi(t))
    (out / "sway.conf").write_text(render_sway(t))


def apply_app_themes(t: dict, out: Path) -> None:
    """書き出しをアプリに渡し、読み直せるものは読み直させる。"""
    # fcitx5 はテーマのフォルダから読むので、そこへ置いてから読み直させる
    fdir = DATA / "fcitx5" / "themes" / "theta"
    fdir.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(out / "fcitx5-theme.conf", fdir / "theme.conf")
    run("fcitx5-remote", "-r")
    # btop はテーマを名前で探す（~/.config/btop/themes/<名前>.theme）
    bdir = HOME / ".config" / "btop" / "themes"
    bdir.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(out / "btop.theme", bdir / "theta.theme")
    apply_vscode(t)
    run("gsettings", "set", "org.gnome.desktop.interface", "accent-color", accent_name(t))
    run("swaymsg", "reload")


# ---------------------------------------------------------------- Chrome のテーマ（拡張機能）


def chrome_theme_files(t: dict, wallpaper: Path) -> dict[str, bytes]:
    """Chrome のテーマの中身（manifest と画像）。今のテーマの色と壁紙から作る。"""
    c = t["colors"]
    dark = t["mode"] == "dark"
    gold = c["accent"]
    frame = c["bg"]
    toolbar = c["raised"] if t["style"] != "gazee" else c["panel"]

    def col(h: str) -> list[int]:
        return list(rgb(h))

    # 新しいタブの背景＝壁紙、窓の上の帯＝壁紙の上の方を横に伸ばしたもの
    # 新しいタブは 16:9 の 1920×1080 に切り抜く。縦長の壁紙（GPD など）を幅 1920 に伸ばすと 1920×2880 になり、
    # Chrome が「画像をデコードできません」でテーマごと入れなくなる
    from PIL import ImageOps
    wp = Image.open(wallpaper).convert("RGB")
    ntp = io.BytesIO()
    ImageOps.fit(wp, (1920, 1080), Image.LANCZOS).save(ntp, "PNG", optimize=True)
    fr = io.BytesIO()
    wp.crop((0, 0, wp.width, max(1, wp.height // 8))).resize((1600, 120), Image.LANCZOS).save(fr, "PNG", optimize=True)

    manifest = {
        "manifest_version": 3,
        "name": f"Theta {t['label']}",
        "description": f"Theta OS のテーマ「{t['label']}」に合わせた Chrome のテーマ（theta-theme が自動生成）",
        "version": "0.0.0.0",  # 書き出すときに入れる
        "theme": {
            "images": {"theme_frame": "frame.png", "theme_ntp_background": "ntp.png"},
            "colors": {
                "frame": col(frame), "frame_inactive": col(mix(frame, "#000000", 0.25)),
                "frame_incognito": col(mix(frame, "#000000", 0.4)), "frame_incognito_inactive": col(mix(frame, "#000000", 0.55)),
                "toolbar": col(toolbar), "tab_text": col(c["fg"]),
                "tab_background_text": col(c["muted"]), "tab_background_text_inactive": col(c["faint"]),
                "bookmark_text": col(c["fg"]), "toolbar_text": col(c["fg"]),
                "toolbar_button_icon": col(gold), "omnibox_background": col(c["panel"]), "omnibox_text": col(c["fg"]),
                "ntp_background": col(c["bg"]), "ntp_text": col(c["fg"]), "ntp_link": col(gold), "ntp_header": col(gold),
                "button_background": col(c["panel"]),
            },
            "tints": {"buttons": [-1, -1, -1]},
            "properties": {"ntp_background_alignment": "center", "ntp_background_repeat": "no-repeat",
                           "ntp_logo_alternate": 1 if dark else 0},
        },
    }
    return {"manifest.json": json.dumps(manifest, ensure_ascii=False, indent=2).encode(),
            "frame.png": fr.getvalue(), "ntp.png": ntp.getvalue()}


def _pb_field(num: int, data: bytes) -> bytes:
    """protobuf の length-delimited なフィールド（CRX3 のヘッダ用の最小限）。"""
    def varint(n: int) -> bytes:
        out = b""
        while True:
            b = n & 0x7F
            n >>= 7
            out += bytes([b | (0x80 if n else 0)])
            if not n:
                return out
    return varint((num << 3) | 2) + varint(len(data)) + data


def pack_crx3(files: dict[str, bytes], key_path: Path) -> tuple[bytes, str]:
    """拡張機能を CRX3 に詰めて署名する。鍵は一度作って取っておく（拡張機能の ID が変わらないように）。"""
    import struct
    import zipfile
    from cryptography.hazmat.primitives import hashes, serialization
    from cryptography.hazmat.primitives.asymmetric import padding, rsa

    if key_path.exists():
        key = serialization.load_pem_private_key(key_path.read_bytes(), password=None)
    else:
        key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
        key_path.parent.mkdir(parents=True, exist_ok=True)
        key_path.write_bytes(key.private_bytes(serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8,
                                               serialization.NoEncryption()))
        key_path.chmod(0o600)
    pub = key.public_key().public_bytes(serialization.Encoding.DER, serialization.PublicFormat.SubjectPublicKeyInfo)
    crx_id = hashlib.sha256(pub).digest()[:16]
    ext_id = "".join(chr(ord("a") + int(ch, 16)) for ch in crx_id.hex())

    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_DEFLATED) as z:
        for name, data in files.items():
            z.writestr(name, data)
    archive = buf.getvalue()

    signed_header = _pb_field(1, crx_id)
    to_sign = b"CRX3 SignedData\x00" + struct.pack("<I", len(signed_header)) + signed_header + archive
    sig = key.sign(to_sign, padding.PKCS1v15(), hashes.SHA256())
    header = _pb_field(2, _pb_field(1, pub) + _pb_field(2, sig)) + _pb_field(10000, signed_header)
    crx = b"Cr24" + struct.pack("<I", 3) + struct.pack("<I", len(header)) + header + archive
    return crx, ext_id


def write_chrome_theme(t: dict, out: Path) -> str | None:
    """Chrome／Chromium に「外部の拡張機能」としてテーマを渡す。
    NixOS 側で /usr/share/google-chrome/extensions（と chromium）を ~/.local/state/theta/chrome-ext に向けてある。
    Chrome は次に起動したときに新しい版を読み込む。"""
    try:
        files = chrome_theme_files(t, out / "wallpaper.png")
        now = time.localtime()
        version = f"1.{now.tm_year - 2000}.{now.tm_yday}.{(now.tm_hour * 3600 + now.tm_min * 60 + now.tm_sec) // 2}"
        man = json.loads(files["manifest.json"])
        man["version"] = version
        # 画像の名前に版を入れる（Chrome は同じ名前の背景を覚えていて、差し替えても前の絵を出すことがある）
        tag = version.replace(".", "-")
        for key, fname in list(man["theme"]["images"].items()):
            new = fname.replace(".png", f"-{tag}.png")
            files[new] = files.pop(fname)
            man["theme"]["images"][key] = new
        files["manifest.json"] = json.dumps(man, ensure_ascii=False, indent=2).encode()
        crx, ext_id = pack_crx3(files, CONFIG / "chrome-theme.pem")
    except Exception as e:  # Chrome のテーマが作れなくても、ほかの切り替えは続ける
        print(f"Chrome のテーマを作れませんでした: {e}", file=sys.stderr)
        return None
    ext_dir = STATE / "chrome-ext"
    ext_dir.mkdir(parents=True, exist_ok=True)
    crx_path = STATE / "chrome" / "theta-theme.crx"
    crx_path.parent.mkdir(parents=True, exist_ok=True)
    crx_path.write_bytes(crx)
    for old in ext_dir.glob("*.json"):
        if old.stem != ext_id:
            old.unlink()
    (ext_dir / f"{ext_id}.json").write_text(json.dumps({"external_crx": str(crx_path), "external_version": version}))
    return ext_id


# ---------------------------------------------------------------- 書き出し・切替


MAP_DEFAULT = {"center": 150, "top": 84, "bottom": -66, "fade": 0.16}


def make_map(t: dict, width: int = 2400) -> Image.Image:
    """世界地図（正距円筒図法・太平洋中心）。陸地を紺、海岸線を金、緯線経線を細く。昼夜などはシェルが重ねる。"""
    c = t["colors"]
    m = dict(MAP_DEFAULT, **((t.get("core") or {}).get("map") or {}))
    left = m["center"] - 180
    top, bottom = m["top"], m["bottom"]
    ss = 2  # 2 倍で描いて縮め、線をなめらかに
    W = width * ss
    H = round(W * (top - bottom) / 360)
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    def X(lon: float) -> float:
        return (lon - left) / 360 * W

    def Y(lat: float) -> float:
        return (top - lat) / (top - bottom) * H

    # 緯線・経線（30 度ごと）、赤道・回帰線
    grid = rgb(c["accent2"]) + (26,)
    for lon in range(-180, 181, 30):
        x = X(lon) % W
        d.line([(x, 0), (x, H)], fill=grid, width=ss)
    for lat in range(-60, 91, 30):
        if bottom < lat < top:
            d.line([(0, Y(lat)), (W, Y(lat))], fill=grid, width=ss)
    for lat, a in ((0, 90), (23.44, 55), (-23.44, 55)):
        y = Y(lat)
        for x0 in range(0, W, 14 * ss):
            d.line([(x0, y), (x0 + 7 * ss, y)], fill=rgb(c["accent2"]) + (a // 2,), width=ss)

    data = json.loads((ASSETS_DIR / "maps" / "land-50m.json").read_text())
    # 背景に溶け込むよう、陸地は薄い青、海岸線は控えめな金
    land = rgb(mix(c["panel"], c["accent2"], 0.35)) + (70,)
    coast = rgb(c["accent"]) + (150,)
    shapes = []
    for ring in data["rings"]:
        pts = []
        prev = None
        for i in range(0, len(ring), 2):
            lon, lat = ring[i], ring[i + 1]
            lon = (lon - left) % 360 + left
            if prev is not None:
                # 継ぎ目をまたぐときは、前の点に近い側へずらして形を保つ
                while lon - prev > 180:
                    lon -= 360
                while prev - lon > 180:
                    lon += 360
            prev = lon
            pts.append((X(lon), Y(lat)))
        shapes.append(pts)
    for pts in shapes:
        for off in (-W, 0, W):
            q = [(x + off, y) for x, y in pts]
            if max(x for x, _ in q) < 0 or min(x for x, _ in q) > W:
                continue
            d.polygon(q, fill=land)
    for pts in shapes:
        for off in (-W, 0, W):
            q = [(x + off, y) for x, y in pts]
            if max(x for x, _ in q) < 0 or min(x for x, _ in q) > W:
                continue
            d.line(q + [q[0]], fill=coast, width=max(1, int(1.2 * ss)))
    img = img.resize((width, round(H / ss)), Image.LANCZOS)
    # 上下の端を透明にぼかして、背景につなげる（左右は一周つながっているのでそのまま）
    f = float(m.get("fade", 0))
    if f > 0:
        h2 = img.height
        ramp = Image.new("L", (1, h2))
        fp = max(1, int(h2 * f))
        for yy in range(h2):
            e = min(yy, h2 - 1 - yy) / fp
            ramp.putpixel((0, yy), int(255 * max(0.0, min(1.0, e)) ** 1.5))
        a = ImageChops.multiply(img.getchannel("A"), ramp.resize(img.size))
        img.putalpha(a)
    return img


def render_stamp(t: dict, size: tuple[int, int]) -> str:
    """書き出しの「何で作ったか」：この版の theta-theme・テーマの中身・画面の大きさ・タイトルバーの有無。同じなら作り直さない。"""
    base = {k: v for k, v in t.items() if k not in ("glass", "opacity", "glass_base", "glass_k")}
    base["glass"] = t.get("glass_base", t.get("glass"))  # つまみの値では作り直さない（透けるものだけ書き直す）
    h = hashlib.sha256(json.dumps(base, sort_keys=True, ensure_ascii=False).encode()).hexdigest()[:16]
    return f"{Path(__file__).resolve()}|{h}|{size[0]}x{size[1]}|{windowbar_on()}|{prefs().get('core_mode', '')}"


def render(t: dict, out: Path, size: tuple[int, int] | None = None) -> None:
    out.mkdir(parents=True, exist_ok=True)
    size = size or screen_size()
    (out / ".stamp").unlink(missing_ok=True)
    wp = make_wallpaper(t, size)
    wp.save(out / "wallpaper.png", optimize=False)
    make_preview(t, wp).save(out / "preview.png")
    (out / "hyprland.conf").write_text(render_hyprland(t))
    (out / "kitty.conf").write_text(render_kitty(t))
    (out / "ghostty.conf").write_text(render_ghostty(t))
    (out / "niri.kdl").write_text(render_niri(t))
    (out / "rofi.rasi").write_text(render_rofi(t))
    (out / "mako.conf").write_text(render_mako(t))
    (out / "gtk.css").write_text(render_gtk_css(t))
    boot = Path(os.environ.get("THETA_LOCK_SEAL", "")).parent
    if t["style"] == "agency" and (boot / "seal.png").exists():
        import getpass
        lw, lh, sc = lock_screen()
        make_lock_scene(boot, getpass.getuser(), lw, lh, sc).convert("RGB").save(out / "lock.png")
        (out / "hyprlock.conf").write_text(render_hyprlock_secured(t, out / "lock.png", lw, lh, sc))
    else:
        (out / "hyprlock.conf").write_text(render_hyprlock(t, out / "wallpaper.png"))
    write_app_themes(t, out)
    (out / "theme.json").write_text(json.dumps(t, ensure_ascii=False, indent=2))
    if t.get("core"):
        make_map(t, width=size[0]).save(out / "map.png")
    (out / ".stamp").write_text(render_stamp(t, size))


def run(*cmd: str, check: bool = False) -> None:
    env = None
    # gsettings は「設定の一覧（スキーマ）」が見つからないと何もしない。NixOS ではふつうの場所に無いので、包みが渡す場所を使う
    if cmd and cmd[0] == "gsettings" and os.environ.get("THETA_GSETTINGS_SCHEMAS"):
        env = dict(os.environ, GSETTINGS_SCHEMA_DIR=os.environ["THETA_GSETTINGS_SCHEMAS"])
    try:
        subprocess.run(list(cmd), check=check, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=15, env=env)
    except (OSError, subprocess.SubprocessError):
        pass


def spawn(*cmd: str) -> None:
    try:
        subprocess.Popen(list(cmd), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    except OSError:
        pass


def running(name: str) -> bool:
    return subprocess.run(["pgrep", "-x", name], capture_output=True).returncode == 0


def icon_theme_name(t: dict) -> str:
    d = DATA / "icons" / f"theta-{t['name']}"
    return d.name if (d / "index.theme").exists() else t["icons"]["base"]


SHELL_DIR = os.environ.get("THETA_SHELL_DIR", str(Path(__file__).resolve().parents[2] / "shell"))


def prefs() -> dict:
    try:
        return json.loads((STATE / "prefs.json").read_text())
    except (OSError, json.JSONDecodeError):
        return {}


def set_pref(key: str, value) -> None:
    p = prefs()
    p[key] = value
    STATE.mkdir(parents=True, exist_ok=True)
    (STATE / "prefs.json").write_text(json.dumps(p, ensure_ascii=False))


GREETER_DIR = Path(os.environ.get("THETA_GREETER_DIR", "/var/lib/theta/greeter"))


def write_greeter(t: dict, out: Path) -> None:
    """ログイン画面（greeter）用に、今のテーマと壁紙を共有の場所へ置く（ログイン画面はホームを読めないため）。"""
    if not GREETER_DIR.is_dir() or not os.access(GREETER_DIR, os.W_OK):
        return
    import getpass
    tmp = GREETER_DIR / "wallpaper.png.tmp"
    shutil.copyfile(out / "wallpaper.png", tmp)
    tmp.replace(GREETER_DIR / "wallpaper.png")
    data = dict(t, user=getpass.getuser(), render=str(GREETER_DIR), wallpaper_path=str(GREETER_DIR / "wallpaper.png"))
    with open(GREETER_DIR / "shell.json", "w", encoding="utf-8") as f:
        f.write(json.dumps(data, ensure_ascii=False))


def app_icon_files(t: dict) -> dict:
    """Gemini で描いたアイコン（~/.local/share/icons/theta-<名前>/）の 名前 → 場所。シェルはこれを直接使う。
    描き直したら新しく読むように、場所の後ろに ?v=<更新時刻> を付ける"""
    d = DATA / "icons" / f"theta-{t['name']}" / "256x256" / "apps"
    try:
        return {p.stem: f"{p}?v={int(p.stat().st_mtime)}" for p in d.glob("*.png")}
    except OSError:
        return {}


def write_shell_state(t: dict, out: Path) -> None:
    """Quickshell が読むテーマ。置き換えずに中身を書き換える（ファイルの見張りが外れないように）。"""
    t = dict(t)
    if t.get("core"):
        t["core"] = dict(t["core"], mode=prefs().get("core_mode", t["core"].get("mode", "seal")),
                         map=dict(MAP_DEFAULT, **(t["core"].get("map") or {})))
    data = json.dumps(dict(t, render=str(out), wallpaper_path=str(out / "wallpaper.png"),
                           live=prefs().get("live", True) is not False, app_icons=app_icon_files(t)),
                      ensure_ascii=False)
    p = STATE / "shell.json"
    with open(p, "w", encoding="utf-8") as f:
        f.write(data)


def shell_reload() -> bool:
    """動いているシェルに読み直させる。動いていなければ False。"""
    try:
        r = subprocess.run(["qs", "-p", SHELL_DIR, "ipc", "call", "theta", "reload"],
                           capture_output=True, timeout=5)
        return r.returncode == 0
    except (OSError, subprocess.SubprocessError):
        return False


def search() -> None:
    """Super+Space。SECURED では上のバーの検索を開く。検索のないテーマ（またはシェルが動いていない）ときは rofi"""
    r = subprocess.run(["qs", "-p", SHELL_DIR, "ipc", "call", "theta", "search"],
                       capture_output=True, text=True)
    if r.returncode != 0 or r.stdout.strip() != "true":
        spawn("rofi", "-show", "drun")


def wifi() -> None:
    """無線 LAN を一覧から選んでつなぐ（シェルの窓）。シェルが動いていないときは nm-connection-editor"""
    r = subprocess.run(["qs", "-p", SHELL_DIR, "ipc", "call", "theta", "wifi"],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if r.returncode != 0:
        spawn("nm-connection-editor")


def start() -> None:
    """Super を 1 回だけ押す（keyd が F13 に変える）：下のバーの START（全アプリ）。START のないテーマは rofi"""
    r = subprocess.run(["qs", "-p", SHELL_DIR, "ipc", "call", "theta", "start"],
                       capture_output=True, text=True)
    if r.returncode != 0 or r.stdout.strip() != "true":
        spawn("rofi", "-show", "drun")


def overview() -> None:
    """Super+Tab・3 本指で上：ミッションコントロール（窓を並べて見せる）。どのテーマでも。Niri では Niri の概観"""
    if on_niri():
        run("niri", "msg", "action", "toggle-overview")
        return
    subprocess.run(["qs", "-p", SHELL_DIR, "ipc", "call", "theta", "overview"],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def keys() -> None:
    """Super+/：キーの一覧（ショートカット）を出す・閉じる"""
    subprocess.run(["qs", "-p", SHELL_DIR, "ipc", "call", "theta", "keys"],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def bars() -> None:
    """Super+B：上下左右のバーを一時的に隠す・戻す（窓の上の帯がバーの下に入って掴めないときなど）"""
    subprocess.run(["qs", "-p", SHELL_DIR, "ipc", "call", "theta", "bars"],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def stage() -> None:
    """Super+S：ステージマネージャの入・切（今のアプリだけ真ん中、ほかは左の列に）"""
    if on_niri():
        run("notify-send", "-a", "Theta", "ステージマネージャ", "Niri のセッションでは使えません（Hyprland のセッションで使えます）")
        return
    r = subprocess.run(["qs", "-p", SHELL_DIR, "ipc", "call", "theta", "stage"], capture_output=True, text=True)
    if r.returncode == 0:
        run("notify-send", "-a", "Theta", "ステージマネージャ",
            "入れました（ほかのアプリは左の列に）" if r.stdout.strip() == "true" else "切りました（窓を元に戻しました）")


def voice() -> None:
    """Super+M。声でアプリを起動（SECURED の START）。ほかのテーマでは何もしない"""
    subprocess.run(["qs", "-p", SHELL_DIR, "ipc", "call", "theta", "voice"], capture_output=True)


def start_shell() -> None:
    """バー（Quickshell）を起動する。数秒たっても応答しなければ、ソフトウェア描画で起動し直す
    （VM などで 3D の描画がうまく使えないとき用）。"""
    if shell_reload():
        return
    spawn("qs", "-p", SHELL_DIR)
    for _ in range(16):
        time.sleep(0.5)
        if shell_reload():
            return
    run("pkill", "-f", f"qs -p {SHELL_DIR}")
    env = dict(os.environ, QT_QUICK_BACKEND="software", QSG_RHI_BACKEND="software", LIBGL_ALWAYS_SOFTWARE="1")
    try:
        subprocess.Popen(["qs", "-p", SHELL_DIR], env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                         start_new_session=True)
    except OSError:
        return
    run("notify-send", "-a", "Theta", "バー", "3D の描画が使えないため、ソフトウェア描画でバーを起動しました")


def shell_owns_notifications(t: dict) -> bool:
    """SECURED（agency）ではシェル自身が通知を受け取り、右下とベルの一覧に出す。ほかのテーマは mako。"""
    return t.get("style") == "agency"


def start_notifier(t: dict) -> None:
    """通知の受け口を 1 つだけにする（同じ名前を二者で取り合わないように）。start_shell の後に呼ぶ。"""
    if shell_owns_notifications(t):
        return
    for _ in range(10):  # シェルが受け口を手放すまで少し待つ
        if running("mako"):
            return
        spawn("mako")
        time.sleep(0.3)


# Theta Hatch シリーズのアプリ（Linux 版）に今のテーマに合うスキンを知らせる（Theta.Hatch.Series の spec/THETA_LINUX_SPEC.md）
HATCH_SKINS = {"secured": "aurum", "dark": "dark", "light": "light", "gazee": "gazee"}


def write_hatch(name: str, t: dict) -> None:
    """~/.config/theta/hatch.json：{"ui.skin": "<スキン>", "theme": "<テーマ>", "at": "<時刻>"}。アプリはこれを見てスキンを合わせる。"""
    skin = t.get("hatchSkin") or HATCH_SKINS.get(name, "dark" if t["mode"] == "dark" else "light")
    CONFIG.mkdir(parents=True, exist_ok=True)
    data = {"ui.skin": skin, "theme": name, "at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())}
    tmp = CONFIG / "hatch.json.tmp"
    tmp.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n")
    tmp.replace(CONFIG / "hatch.json")


def apply(name: str, reload: bool = True, transition: bool = True, only_if_stale: bool = False) -> None:
    themes = load_themes()
    if name not in themes:
        sys.exit(f"テーマ「{name}」がありません。theta-theme list で確認してください。")
    t = with_opacity(themes[name])
    out = STATE / "render" / name
    size = screen_size()
    try:
        fresh = only_if_stale and (out / ".stamp").read_text() == render_stamp(t, size)
    except OSError:
        fresh = False
    if not fresh:
        render(t, out, size)
    else:
        render_glassy(t, out)  # 透け具合のつまみは絵を作り直さずに効かせる
    cur = STATE / "current"
    tmp = STATE / "current.tmp"
    if tmp.is_symlink() or tmp.exists():
        tmp.unlink()
    tmp.symlink_to(out)
    # current が symlink でなく本物のディレクトリだと os.replace が
    # 「ディレクトリです」で失敗する（例：初めてのログインで niri.kdl の置き場として作られたまま）
    if cur.exists() and not cur.is_symlink():
        shutil.rmtree(cur)
    tmp.replace(cur)
    (STATE / "theme").write_text(name)
    write_hatch(name, t)
    write_shell_state(t, out)
    write_greeter(t, out)
    write_chrome_theme(t, out)
    apply_app_themes(t, out)
    if not reload:
        return
    # 動いているものに読み直させる
    run("hyprctl", "reload")
    if running("awww-daemon"):
        args = ["awww", "img", str(out / "wallpaper.png")]
        if transition:
            args += ["--transition-type", "grow" if t["style"] == "gazee" else "wipe",
                     "--transition-duration", "1.2", "--transition-fps", "60"]
        run(*args)
    if shell_owns_notifications(t):
        run("pkill", "-x", "mako")
    start_shell()
    start_notifier(t)
    run("pkill", "-USR1", "-x", "kitty")
    run("pkill", "-USR2", "-x", "ghostty")  # Ghostty は USR2 で設定を読み直す
    if running("mako"):
        run("makoctl", "reload")
    run("gsettings", "set", "org.gnome.desktop.interface", "color-scheme",
        "prefer-dark" if t["mode"] == "dark" else "prefer-light")
    run("gsettings", "set", "org.gnome.desktop.interface", "gtk-theme",
        "adw-gtk3-dark" if t["mode"] == "dark" else "adw-gtk3")
    run("gsettings", "set", "org.gnome.desktop.interface", "icon-theme", icon_theme_name(t))
    run("gsettings", "set", "org.gnome.desktop.interface", "font-name", f"{t['fonts']['ui']} 11")
    run("notify-send", "-a", "Theta", "-i", str(out / "preview.png"), f"テーマ：{t['label']}", t["description"])


def set_core(mode: str) -> None:
    """中央の表示を切り替える（seal：金の紋章、map：世界地図）。"""
    set_pref("core_mode", mode)
    name = current_name()
    t = load_themes().get(name)
    if t:
        write_shell_state(t, STATE / "render" / name)
        shell_reload()


def boot() -> None:
    """ログインした直後（Hyprland の exec-once）。待たせないよう、絵の作り直しは要るときだけ、バー（入場の演出）を先に。"""
    name = current_name()
    if name not in load_themes():
        name = DEFAULT_THEME
    # 初めてのログインなどで今のテーマのファイルがまだ無いと、Hyprland は読めずにエラーを出す。作ったあと読み直させる
    missing = not (STATE / "current" / "hyprland.conf").exists()
    apply(name, reload=False, only_if_stale=True)
    if missing:
        run("hyprctl", "reload")
    t = load_themes()[name]
    start_shell()
    # 壁紙：awww は前回の絵を覚えていて最初にそれを出すので（別のテーマの絵が一瞬見える）、覚えた絵は使わない
    if not running("awww-daemon"):
        spawn("awww-daemon", "--no-cache", "--quiet")
        for _ in range(30):
            time.sleep(0.1)
            if subprocess.run(["awww", "query"], capture_output=True).returncode == 0:
                break
    run("awww", "img", str(STATE / "current" / "wallpaper.png"), "--transition-type", "fade")
    start_notifier(t)
    run("gsettings", "set", "org.gnome.desktop.interface", "color-scheme",
        "prefer-dark" if t["mode"] == "dark" else "prefer-light")
    run("gsettings", "set", "org.gnome.desktop.interface", "gtk-theme",
        "adw-gtk3-dark" if t["mode"] == "dark" else "adw-gtk3")
    run("gsettings", "set", "org.gnome.desktop.interface", "icon-theme", icon_theme_name(t))


def rofi_select(entries: list[tuple[str, str]], prompt: str, extra: list[str] | None = None) -> str | None:
    """entries: (表示, アイコンのパス)。選んだ表示の文字列を返す。"""
    data = "".join(f"{label}\0icon\x1f{icon}\n" for label, icon in entries)
    cmd = ["rofi", "-dmenu", "-i", "-p", prompt, "-show-icons", "-format", "s"] + (extra or [])
    try:
        r = subprocess.run(cmd, input=data, capture_output=True, text=True)
    except OSError:
        return None
    return r.stdout.strip() or None


def menu() -> None:
    themes = load_themes()
    cur = current_name()
    previews = []
    for name, t in themes.items():
        p = STATE / "render" / name / "preview.png"
        if not p.exists():
            render(t, STATE / "render" / name)
        mark = "●" if name == cur else "  "
        previews.append((f"{mark} {t['label']}  —  {t['description']}", str(p)))
    actions = []
    if themes.get(cur, {}).get("core"):
        nxt = "seal" if prefs().get("core_mode", "seal") == "map" else "map"
        actions.append((f"✦ 中央の表示を{'金の紋章' if nxt == 'seal' else '世界地図'}にする", "preferences-desktop"))
    actions += [
        (f"✦ 窓のタイトルバー（×）を{'消す' if windowbar_on() else '出す'}", "window-close"),
        (f"✦ 透け具合（今 {round(with_opacity(themes[cur])['opacity'] * 100) if cur in themes else 100} %）", "preferences-desktop-display"),
        ("✦ アイコンを Gemini で描き直す（今のテーマ）", "image-x-generic"),
        ("✦ Gemini の API キーを入れる", "dialog-password"),
    ]
    theme_css = (
        'window { width: 900px; } listview { columns: 1; lines: 5; } '
        'element { orientation: horizontal; padding: 8px; } element-icon { size: 120px; }'
    )
    pick = rofi_select(previews + actions, "テーマ", ["-theme-str", theme_css])
    if not pick:
        return
    if pick.startswith("✦ 中央の表示"):
        set_core("map" if "世界地図" in pick else "seal")
        return
    if pick.startswith("✦ 窓のタイトルバー"):
        set_windowbar("toggle")
        return
    if pick.startswith("✦ 透け具合"):
        set_opacity("menu")
        return
    if pick.startswith("✦ アイコン"):
        spawn(sys.executable, "-I", str(Path(__file__).resolve()), "icons", "--notify")
        return
    if pick.startswith("✦ Gemini"):
        ask_key()
        return
    for name, t in themes.items():
        if f" {t['label']}  —" in pick:
            apply(name)
            return


# ---------------------------------------------------------------- Gemini アイコン

DEFAULT_MODEL = "gemini-3.1-flash-image"
FALLBACK_MODELS = ["gemini-3.1-flash-image", "gemini-2.5-flash-image"]
SIZE = 256

# Theta Home Hatch（IconStyle.kt）と同じ頼み方
COLORS_RULE = (
    "Output a square 1:1 image using ONLY three flat colors: pure white (#FFFFFF) for the background, "
    "pure black (#000000) for the main symbol, and pure red (#FF0000) for one small accent part "
    "(for example a dot, an inner detail or a highlight that was a different color in the original). "
    "Keep the recognizable silhouette or logo shape of the original so people can still tell which app it is. "
    "Remove gradients, shadows, textures and small text. Centered with some margin. "
    "No border, no frame, no extra elements, no other colors."
)
TONE_PROMPTS = {
    "hud": "Redraw this app icon as a minimal three-tone stencil for a dark sci-fi HUD launcher. "
           "Use bold, clean, flat geometric shapes with straight edges and sharp corners, like a cockpit instrument label. ",
    "pixel": "Redraw this app icon as 1-bit style pixel art for a retro green-screen terminal and a handheld LCD game console. "
             "Use a coarse grid of about 20 x 20 big square pixels, hard stair-stepped edges, no anti-aliasing, "
             "no curves smoother than the pixel grid. Think of an 8-bit computer or an old pocket game. ",
    "round": "Redraw this app icon as a cute, friendly sticker-style symbol for a pastel, soft and playful launcher. "
             "Use chunky rounded shapes with soft round corners and a thick, even outline, simple and bubbly like a kawaii icon set. ",
    "line": "Redraw this app icon as a calm, minimal functionalist symbol in the spirit of 1960s German product design. "
            "Use simple circles, rounded rectangles and thin even strokes with generous negative space, precise and quiet, no decoration. ",
}
FULL_RULES = (
    " Keep the main motif of the original icon so it stays recognizable. Fill the whole square edge to edge with the background; "
    "no rounded mask, no frame, no text, no letters, no logos. Output a single square 1:1 image."
)


class ModelNotFound(Exception):
    pass


def key_file() -> Path:
    return CONFIG / "gemini.key"


def get_key() -> str | None:
    if os.environ.get("GEMINI_API_KEY"):
        return os.environ["GEMINI_API_KEY"]
    try:
        k = key_file().read_text().strip()
        return k or None
    except OSError:
        return None


def ask_key() -> str | None:
    try:
        r = subprocess.run(["rofi", "-dmenu", "-password", "-p", "Gemini API キー", "-lines", "0",
                            "-mesg", "Google AI Studio で作ったキーを貼り付けて Enter（このPCの ~/.config/theta に保存）"],
                           input="", capture_output=True, text=True)
        k = r.stdout.strip()
    except OSError:
        k = input("Gemini API キー: ").strip()
    if not k:
        return None
    CONFIG.mkdir(parents=True, exist_ok=True)
    kf = key_file()
    kf.write_text(k + "\n")
    kf.chmod(0o600)
    return k


def gemini_image(key: str, model: str, prompt: str, png: bytes | None) -> Image.Image:
    parts: list[dict] = [{"text": prompt}]
    if png is not None:
        parts.append({"inline_data": {"mime_type": "image/png", "data": base64.b64encode(png).decode()}})
    body = json.dumps({
        "contents": [{"role": "user", "parts": parts}],
        "generationConfig": {"responseModalities": ["TEXT", "IMAGE"]},
    }).encode()
    last: Exception | None = None
    models = ([model] if "image" in model else []) + [m for m in FALLBACK_MODELS if m != model]
    for m in models:
        req = urllib.request.Request(
            f"https://generativelanguage.googleapis.com/v1beta/models/{m}:generateContent",
            data=body, headers={"Content-Type": "application/json", "x-goog-api-key": key}, method="POST")
        try:
            with urllib.request.urlopen(req, timeout=120) as res:
                data = json.load(res)
        except urllib.error.HTTPError as e:
            if e.code == 404:
                last = ModelNotFound(m)
                continue
            raise RuntimeError(f"Gemini {m}: HTTP {e.code} {e.read()[:300]!r}") from e
        for cand in data.get("candidates", []):
            for part in cand.get("content", {}).get("parts", []):
                inline = part.get("inlineData") or part.get("inline_data")
                if inline and inline.get("data"):
                    return Image.open(io.BytesIO(base64.b64decode(inline["data"]))).convert("RGB")
        raise RuntimeError(f"Gemini {m}: 画像が返りませんでした")
    raise RuntimeError(f"使える画像モデルがありません ({last})")


def to_tone_mask(img: Image.Image) -> Image.Image:
    """白・黒・赤の絵を 0（地）・1（基本）・2（アクセント）の段にする。"""
    img = img.resize((SIZE, SIZE), Image.LANCZOS)
    src = img.load()
    out = Image.new("L", (SIZE, SIZE), 0)
    dst = out.load()
    for y in range(SIZE):
        for x in range(SIZE):
            r, g, b = src[x, y]
            if r > 150 and g < 110 and b < 110:
                dst[x, y] = 2
            elif r + g + b < 3 * 110:
                dst[x, y] = 1
    return out


def paint_tone(mask: Image.Image, t: dict) -> Image.Image:
    c = t["colors"]
    pal = [rgb(c["panel"]), rgb(c["fg"]), rgb(c["accent"])]
    img = Image.new("RGB", mask.size)
    m, p = mask.load(), img.load()
    for y in range(mask.size[1]):
        for x in range(mask.size[0]):
            p[x, y] = pal[min(m[x, y], 2)]
    d = ImageDraw.Draw(img)
    w = max(2, SIZE // 96)
    d.rectangle([0, 0, SIZE - 1, SIZE - 1], outline=rgb(c["line"]), width=w)
    return img


def desktop_entries() -> list[dict]:
    dirs = [DATA] + [Path(p) for p in os.environ.get("XDG_DATA_DIRS", "/run/current-system/sw/share").split(":") if p]
    seen: dict[str, dict] = {}
    for d in dirs:
        appdir = d / "applications"
        if not appdir.is_dir():
            continue
        for f in appdir.rglob("*.desktop"):
            app_id = str(f.relative_to(appdir)).replace("/", "-")
            if app_id in seen:
                continue
            cp = configparser.ConfigParser(interpolation=None, strict=False)
            try:
                cp.read(f, encoding="utf-8")
                e = cp["Desktop Entry"]
            except (configparser.Error, KeyError, UnicodeDecodeError):
                continue
            if e.get("NoDisplay", "false").lower() == "true" or e.get("Hidden", "false").lower() == "true":
                continue
            if e.get("Type", "Application") != "Application" or not e.get("Icon"):
                continue
            seen[app_id] = {"id": app_id, "name": e.get("Name[ja]") or e.get("Name", app_id), "icon": e["Icon"]}
    return sorted(seen.values(), key=lambda a: a["name"].lower())


def find_icon(name: str) -> Path | None:
    if name.startswith("/"):
        p = Path(name)
        return p if p.exists() else None
    dirs = [DATA / "icons"] + [Path(p) / "icons" for p in os.environ.get("XDG_DATA_DIRS", "").split(":") if p]
    best: tuple[int, Path] | None = None
    for base in dirs:
        for theme in ["hicolor", "Papirus", "Adwaita"]:
            root = base / theme
            if not root.is_dir():
                continue
            for p in root.glob(f"*/apps/{name}.*"):
                if p.suffix not in (".png", ".svg"):
                    continue
                size_dir = p.parent.parent.name
                score = 10000 if size_dir == "scalable" or p.suffix == ".svg" else int(size_dir.split("x")[0]) if size_dir[0].isdigit() else 0
                if best is None or score > best[0]:
                    best = (score, p)
        if best:
            return best[1]
    for p in [Path(d) / "pixmaps" for d in os.environ.get("XDG_DATA_DIRS", "").split(":") if d]:
        for ext in (".png", ".svg"):
            if (p / f"{name}{ext}").exists():
                return p / f"{name}{ext}"
    return None


def icon_png(path: Path) -> bytes | None:
    try:
        if path.suffix == ".svg":
            r = subprocess.run(["rsvg-convert", "-w", "192", "-h", "192", "-b", "white", str(path)], capture_output=True, timeout=20)
            return r.stdout if r.returncode == 0 else None
        img = Image.open(path).convert("RGBA").resize((192, 192), Image.LANCZOS)
        bg = Image.new("RGB", img.size, (255, 255, 255))
        bg.paste(img, mask=img.split()[3])
        buf = io.BytesIO()
        bg.save(buf, "PNG")
        return buf.getvalue()
    except Exception:
        return None


def cache_path(t: dict, app: dict) -> Path:
    i = t["icons"]
    folder = f"mask-{i['family']}" if i["mode"] == "tone3" else f"full-{t['name']}"
    h = hashlib.sha1(f"{app['id']}|{app['icon']}".encode()).hexdigest()
    return CACHE / "icons" / folder / f"{h}.png"


# ── フォルダ・ファイルの形のアイコン（Nautilus など）。アプリと同じ描き方で、地は透明・枠なし
#   （名前, 入れる場所, 何の絵か）。Papirus にある細かい名前（image-png など）は、下の FILE_ALIAS で同じ絵に向ける
FILE_ICONS = [
    ("folder", "places", "a plain closed folder"),
    ("folder-documents", "places", "a folder with a small document sheet on it"),
    ("folder-download", "places", "a folder with a small downward arrow on it"),
    ("folder-music", "places", "a folder with a small music note on it"),
    ("folder-pictures", "places", "a folder with a small landscape picture (mountain) on it"),
    ("folder-videos", "places", "a folder with a small film frame / play triangle on it"),
    ("folder-templates", "places", "a folder with a small dashed rectangle on it"),
    ("folder-publicshare", "places", "a folder with a small share symbol (three connected dots) on it"),
    ("folder-remote", "places", "a folder with a small network globe on it"),
    ("user-home", "places", "a folder with a small house on it"),
    ("user-desktop", "places", "a folder with a small monitor screen on it"),
    ("user-trash", "places", "an empty trash bin"),
    ("user-trash-full", "places", "a trash bin with crumpled papers sticking out"),
    ("network-workgroup", "places", "a network: three small computers connected by lines"),
    ("drive-harddisk", "devices", "a hard disk drive box"),
    ("text-x-generic", "mimetypes", "a document sheet with a folded corner and a few text lines"),
    ("application-pdf", "mimetypes", "a document sheet with a folded corner and a bold PDF-like seal mark (no letters)"),
    ("image-x-generic", "mimetypes", "a picture frame with a mountain and a sun"),
    ("audio-x-generic", "mimetypes", "a music note"),
    ("video-x-generic", "mimetypes", "a film strip with a play triangle"),
    ("package-x-generic", "mimetypes", "a compressed archive box with a zipper"),
    ("x-office-document", "mimetypes", "a word processor document sheet with paragraph lines"),
    ("x-office-spreadsheet", "mimetypes", "a spreadsheet sheet with a grid of cells"),
    ("x-office-presentation", "mimetypes", "a presentation slide on a stand with a bar chart"),
    ("text-html", "mimetypes", "a document sheet with angle brackets < >"),
    ("text-x-script", "mimetypes", "a document sheet with a terminal prompt >_"),
    ("application-x-executable", "mimetypes", "a gear inside a square window"),
    ("application-x-generic", "mimetypes", "a blank document sheet with a folded corner"),
]
FILE_PROMPT = ("Draw a file manager icon of {what}. Minimal three-tone stencil for a dark sci-fi HUD: "
               "bold, clean, flat geometric shapes with straight edges and sharp 45-degree chamfered corners, "
               "no rounded corners, like a cockpit instrument label. ")


def file_alias(name: str, ctx: str) -> str | None:
    """Papirus の細かい名前 → 自分で描いた絵の名前（描いていないものは None で Papirus のまま）"""
    n = name.removesuffix("-symbolic")
    if n != name:
        return None
    if ctx == "places":
        return "folder" if n.startswith("folder") else None
    if ctx != "mimetypes":
        return None
    for keys, to in [
        (("spreadsheet", "excel", "csv", "calc", "sheet"), "x-office-spreadsheet"),
        (("presentation", "powerpoint", "impress", "slide"), "x-office-presentation"),
        (("msword", "wordprocessing", "opendocument.text", "rtf", "x-office-document", "writer", "-doc"), "x-office-document"),
        (("pdf",), "application-pdf"),
        (("zip", "tar", "compress", "rar", "7z", "archive", "bzip", "gzip", "xz", "zstd", "lzma", "cpio", "deb", "rpm", "package"), "package-x-generic"),
        (("html", "xml", "css", "json"), "text-html"),
        (("script", "shell", "python", "perl", "ruby", "javascript", "php", "x-source", "-c", "-csrc", "-chdr", "makefile", "rust", "go"), "text-x-script"),
        (("executable", "x-ms-dos", "x-msi", "appimage", "sharedlib"), "application-x-executable"),
    ]:
        if any(k in n for k in keys):
            return to
    for pre, to in [("image-", "image-x-generic"), ("audio-", "audio-x-generic"), ("video-", "video-x-generic"),
                    ("text-", "text-x-generic"), ("application-", "application-x-generic")]:
        if n.startswith(pre):
            return to
    return None


def papirus_dir() -> Path | None:
    for d in [Path(p) / "icons" / "Papirus" / "64x64" for p in os.environ.get("XDG_DATA_DIRS", "/run/current-system/sw/share").split(":") if p]:
        if d.is_dir():
            return d
    return None


def file_cache_path(t: dict, name: str) -> Path:
    return CACHE / "icons" / f"mask-{t['icons']['family']}" / f"file-{name}.png"


def paint_file(mask: Image.Image, t: dict) -> Image.Image:
    """フォルダ・ファイルの絵：地は透明、形は文字の色、目印はアクセントの色"""
    c = t["colors"]
    pal = [(0, 0, 0, 0), rgb(c["fg"]) + (255,), rgb(c["accent"]) + (255,)]
    img = Image.new("RGBA", mask.size)
    m, px = mask.load(), img.load()
    for y in range(mask.size[1]):
        for x in range(mask.size[0]):
            px[x, y] = pal[min(m[x, y], 2)]
    return img


def build_icon_theme(t: dict, apps: list[dict]) -> int:
    """取ってある絵から ~/.local/share/icons/theta-<名前>/ を作る（API は呼ばない）。"""
    root = DATA / "icons" / f"theta-{t['name']}"
    dest = root / "256x256" / "apps"
    if dest.exists():
        shutil.rmtree(dest)
    dest.mkdir(parents=True)
    n = 0
    for app in apps:
        cp = cache_path(t, app)
        if not cp.exists() or app["icon"].startswith("/"):
            continue
        img = Image.open(cp)
        if t["icons"]["mode"] == "tone3":
            img = paint_tone(img.convert("L"), t)
        img.convert("RGB").resize((SIZE, SIZE), Image.LANCZOS).save(dest / f"{app['icon']}.png")
        n += 1
    # フォルダ・ファイル：描いた絵を置き、Papirus の細かい名前は同じ絵へのリンクにする
    ctxs = {"places": "Places", "devices": "Devices", "mimetypes": "MimeTypes"}
    for ctx in ctxs:
        d = root / "256x256" / ctx
        if d.exists():
            shutil.rmtree(d)
        d.mkdir(parents=True)
    have = {}
    for name, ctx, _ in FILE_ICONS:
        cp = file_cache_path(t, name)
        if cp.exists():
            paint_file(Image.open(cp).convert("L"), t).resize((SIZE, SIZE), Image.LANCZOS).save(root / "256x256" / ctx / f"{name}.png")
            have[name] = ctx
    pap = papirus_dir()
    if pap and have:
        for ctx in ("places", "mimetypes"):
            for f in (pap / ctx).glob("*.svg"):
                to = file_alias(f.stem, ctx)
                dst = root / "256x256" / ctx / f"{f.stem}.png"
                if to in have and not dst.exists():
                    dst.symlink_to(Path("..") / have[to] / f"{to}.png")
    dirs = ["256x256/apps"] + [f"256x256/{c}" for c in ctxs]
    (root / "index.theme").write_text(
        "[Icon Theme]\n"
        f"Name=Theta {t['label']}\n"
        f"Comment=Theta OS {t['label']} theme icons (Gemini)\n"
        f"Inherits={t['icons']['base']},hicolor\n"
        f"Directories={','.join(dirs)}\n\n"
        + "".join(f"[{d}]\nSize=256\nMinSize=16\nMaxSize=512\nType=Scalable\nContext={ {'apps': 'Applications', **ctxs}[d.split('/')[1]] }\n\n" for d in dirs)
    )
    # GTK が新しい絵を拾うように、キャッシュを作り直す（無ければ消すだけ）
    (root / "icon-theme.cache").unlink(missing_ok=True)
    return n


def generate_icons(name: str | None, limit: int, force: bool, only: list[str], notify: bool, model: str) -> None:
    themes = load_themes()
    t = themes.get(name or current_name())
    if t is None:
        sys.exit("そのテーマはありません")
    key = get_key() or ask_key()
    if not key:
        sys.exit("API キーがありません（theta-theme key で入れられます）")
    apps = desktop_entries()
    todo = [a for a in apps if (not only or a["id"] in only or a["icon"] in only) and not a["icon"].startswith("/")]
    if not force:
        todo = [a for a in todo if not cache_path(t, a).exists()]
    if limit:
        todo = todo[:limit]
    i = t["icons"]
    prompt = TONE_PROMPTS.get(i["family"], TONE_PROMPTS["hud"]) + COLORS_RULE if i["mode"] == "tone3" \
        else i.get("prompt", "Redraw this app icon in the style of this desktop theme.") + FULL_RULES

    def say(msg: str) -> None:
        print(msg, flush=True)
        if notify:
            run("notify-send", "-a", "Theta", "-h", "string:x-canonical-private-synchronous:theta-icons", "アイコン", msg)

    say(f"{t['label']}：{len(todo)} 個のアイコンを描き直します")
    ok = 0

    def one(app: dict) -> str:
        src = find_icon(app["icon"])
        png = icon_png(src) if src else None
        p = prompt if png else f"{prompt} The app is called \"{app['name']}\"; draw a symbol for it."
        img = gemini_image(key, model, p, png)
        out = cache_path(t, app)
        out.parent.mkdir(parents=True, exist_ok=True)
        (to_tone_mask(img) if i["mode"] == "tone3" else img.resize((SIZE, SIZE), Image.LANCZOS)).save(out)
        return app["name"]

    files = []
    if not only or "files" in only:
        files = [f for f in FILE_ICONS if force or not file_cache_path(t, f[0]).exists()]

    def one_file(f: tuple) -> str:
        name, ctx, what = f
        img = gemini_image(key, model, FILE_PROMPT.format(what=what) + COLORS_RULE.replace(
            "Keep the recognizable silhouette or logo shape of the original so people can still tell which app it is. ", ""), None)
        out = file_cache_path(t, name)
        out.parent.mkdir(parents=True, exist_ok=True)
        to_tone_mask(img).save(out)
        return name

    if files:
        say(f"{t['label']}：フォルダ・ファイルの形 {len(files)} 個も描きます")
    with concurrent.futures.ThreadPoolExecutor(max_workers=3) as ex:
        for f, fut in [(f, ex.submit(one_file, f)) for f in files]:
            try:
                fut.result()
                print(f"  [file] {f[0]}", flush=True)
            except Exception as e:
                print(f"  [file] {f[0]}: 失敗 {e}", file=sys.stderr, flush=True)
        futs = {ex.submit(one, a): a for a in todo}
        for n, fut in enumerate(concurrent.futures.as_completed(futs), 1):
            a = futs[fut]
            try:
                fut.result()
                ok += 1
                print(f"  [{n}/{len(todo)}] {a['name']}", flush=True)
            except Exception as e:  # 1 つ失敗しても続ける
                print(f"  [{n}/{len(todo)}] {a['name']}: 失敗 {e}", file=sys.stderr, flush=True)
            if notify and n % 5 == 0:
                say(f"{t['label']}：{n}/{len(todo)}")
    count = build_icon_theme(t, apps)
    if t["name"] == current_name():
        apply(t["name"], reload=False)  # Rofi のアイコンテーマを書き直す
        run("gsettings", "set", "org.gnome.desktop.interface", "icon-theme", icon_theme_name(t))
        shell_reload()  # START・ドックに新しい絵を読ませる
    say(f"{t['label']}：できました（新しく {ok} 個、全部で {count} 個）")


# ---------------------------------------------------------------- 入口


# ── DeskHatch（Windows・Mac 版）の書き出しファイルから、左右のタブ（~/.config/theta/tabs.json）を作る
DESK_PLACES = {"@pc": "~", "@home": "~", "@documents": "~/Documents", "@downloads": "~/Downloads",
               "@desktop": "~/Desktop", "@pictures": "~/Pictures", "@music": "~/Music", "@videos": "~/Videos"}
TAB_GLYPH = {"folder": "󰉋", "calendar": "󰃭", "month": "󰸗", "mail": "󰇮", "clock": "󰔛", "clipboard": "󰅌", "web": "󰖟"}


def desk_tabs_to_theta(tabs: list) -> tuple[list, list]:
    """DeskHatch のタブ 1 列 → Theta のタブの列。埋め込みはしないので、Web のページは
    メール・カレンダーは自前の表示へ、それ以外は 1 つの WEB タブのボタン（アプリの窓で開く）にまとめる。
    戻り値：(タブ, 持ってこられなかったものの名前)"""
    out, links, skipped = [], [], []

    def add(tid, label, glyph, items, width=440):
        ids = {t["id"] for t in out}
        base, n = re.sub(r"[^a-z0-9_-]", "", tid.lower()) or "tab", 2
        while tid in ids or not tid:
            tid = f"{base}-{n}"; n += 1
        out.append({"id": tid, "label": label.upper() if label.isascii() else label, "icon": glyph,
                    "width": width, "items": items})

    def page(t, url, label):
        u = url or ""
        if "mail.google.com" in u:
            add(t.get("id", "mail"), label, TAB_GLYPH["mail"], [{"type": "mail", "max": 20}])
        elif "calendar.google.com" in u:
            month = not any(k in u for k in ("/day", "/agenda", "/week", "/schedule"))
            add(t.get("id", "calendar"), label, TAB_GLYPH["month" if month else "calendar"],
                [{"type": "calendar", "view": "month" if month else "agenda", "days": 7}], 560 if month else 440)
        elif u.startswith("http"):
            links.append({"label": label, "url": u})
        else:
            skipped.append(label)

    for t in tabs:
        if not isinstance(t, dict):
            continue
        typ, label = t.get("type"), str(t.get("label") or t.get("id") or "TAB")
        if typ == "page":
            page(t, t.get("url"), label)
        elif typ in ("split", "tabs"):
            for pane in t.get("panes") or []:
                page(pane, pane.get("url"), str(pane.get("label") or label))
        elif typ in ("folder", "files"):
            path = t.get("path") or "@pc"
            path = DESK_PLACES.get(path, path)
            if re.match(r"^[A-Za-z]:\\", path):  # Windows のドライブは持ってこられない
                skipped.append(label); continue
            add(t.get("id", "folder"), label, TAB_GLYPH["folder"], [{"type": "folder", "path": path, "view": "grid"}])
        elif typ == "tool" and t.get("tool") in ("clock", "timer", "stopwatch"):
            add(t.get("id", "timer"), label, TAB_GLYPH["clock"], [{"type": "clock"}], 400)
        elif typ == "tool" and t.get("tool") == "clipboard":
            add(t.get("id", "clipboard"), label, TAB_GLYPH["clipboard"], [{"type": "clipboard"}], 420)
        else:  # 電卓・エディタ・ランチャー・アプリの窓など（OS ごとに違うもの）は、今は持ってこない
            skipped.append(label)
    if links:
        add("web", "WEB", TAB_GLYPH["web"], [{"type": "web", "links": links}], 420)
    return out, skipped


def tabs_import(path: str | None) -> None:
    if not path:
        r = subprocess.run(["zenity", "--file-selection", "--title=DeskHatch の書き出しファイル（.json）",
                            "--file-filter=*.json"], capture_output=True, text=True)
        path = r.stdout.strip()
        if not path:
            return
    try:
        d = json.loads(Path(path).read_text(encoding="utf-8"))
        data = d.get("data", d) if isinstance(d, dict) else {}
    except (OSError, ValueError) as e:
        sys.exit(f"読めませんでした：{e}")
    # 画面の端ごとの並び（ss.tabs.<画面>.<端>）。上・下の端は右に寄せる
    sides = {"left": [], "right": []}
    for key, val in data.items():
        if not key.startswith("ss.tabs"):
            continue
        try:
            tabs = json.loads(val) if isinstance(val, str) else val
        except ValueError:
            continue
        if not isinstance(tabs, list):
            continue
        side = "left" if key.endswith(".left") else "right"
        if not sides[side]:
            sides[side] = tabs
    if not sides["left"] and not sides["right"]:
        sys.exit("DeskHatch のタブが見つかりませんでした（設定の書き出しファイルを選んでください）")
    result, skipped = {}, []
    for side, tabs in sides.items():
        result[side], sk = desk_tabs_to_theta(tabs)
        skipped += sk
    if not result["left"]:  # 左が空なら、いつものフォルダとクリップボードを置く
        result["left"] = [{"id": "files", "label": "FILES", "icon": TAB_GLYPH["folder"], "width": 460,
                           "items": [{"type": "folder", "path": "~", "view": "grid"}]},
                          {"id": "clipboard", "label": "CLIPBOARD", "icon": TAB_GLYPH["clipboard"], "width": 420,
                           "items": [{"type": "clipboard"}]}]
    dest = CONFIG / "tabs.json"
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.exists():
        dest.replace(dest.with_suffix(".json.bak"))
    dest.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n")
    n = len(result["left"]) + len(result["right"])
    msg = f"{n} 個のタブを作りました" + (f"（持ってこなかったもの：{'、'.join(skipped[:8])}）" if skipped else "")
    print(msg)
    run("notify-send", "-a", "Theta", "DeskHatch から取り込み", msg)


def main() -> None:
    ap = argparse.ArgumentParser(prog="theta-theme", description="Theta OS のテーマ切替とアイコン生成")
    sub = ap.add_subparsers(dest="cmd")
    sub.add_parser("list")
    p = sub.add_parser("current")
    p.add_argument("--label", action="store_true")
    p = sub.add_parser("apply")
    p.add_argument("name")
    p.add_argument("--no-reload", action="store_true")
    sub.add_parser("boot")
    sub.add_parser("menu")
    sub.add_parser("search")
    sub.add_parser("wifi", help="無線 LAN を一覧から選んでつなぐ")
    sub.add_parser("start", help="スタートメニュー（Super を 1 回だけ押す）")
    sub.add_parser("overview")
    sub.add_parser("shell-dir", help="シェル（Quickshell）のフォルダを出す（qs log -p などに）")
    sub.add_parser("stage")
    sub.add_parser("bars", help="上下左右のバーを隠す・戻す（Super+B）")
    sub.add_parser("keys", help="キーの一覧を出す（Super+/）")
    p = sub.add_parser("live", help="動く壁紙と音のグラフの入・切")
    p.add_argument("mode", choices=["on", "off", "toggle"], nargs="?", default="toggle")
    p = sub.add_parser("opacity", help="透け具合（60〜100 %・menu・reset）")
    p.add_argument("value", nargs="?", default="menu")
    sub.add_parser("voice")
    sub.add_parser("key")
    p = sub.add_parser("windowbar", help="窓の上の帯（× ボタン）を出す・消す")
    p.add_argument("mode", choices=["on", "off", "toggle"], nargs="?", default="toggle")
    p = sub.add_parser("core")
    p.add_argument("mode", choices=["seal", "map"])
    p = sub.add_parser("icons")
    p.add_argument("name", nargs="?")
    p.add_argument("--limit", type=int, default=0)
    p.add_argument("--force", action="store_true")
    p.add_argument("--only", nargs="*", default=[])
    p.add_argument("--notify", action="store_true")
    p.add_argument("--model", default=os.environ.get("THETA_GEMINI_MODEL", DEFAULT_MODEL))
    p = sub.add_parser("tabs-import", help="DeskHatch の書き出しファイルから左右のタブを作る")
    p.add_argument("file", nargs="?")
    p = sub.add_parser("render")
    p.add_argument("name")
    p.add_argument("out")
    p.add_argument("--size", default="2560x1440")
    a = ap.parse_args()

    if a.cmd == "list":
        cur = current_name()
        for name, t in load_themes().items():
            print(f"{'*' if name == cur else ' '} {name:10} {t['label']:10} {t['description']}")
    elif a.cmd == "current":
        n = current_name()
        print(load_themes().get(n, {}).get("label", n) if a.label else n)
    elif a.cmd == "apply":
        apply(a.name, reload=not a.no_reload)
    elif a.cmd == "boot":
        # ログインの直後は画面に出せる所がないので、失敗したら boot.log に残す（デスクトップが出ないときに見る）
        try:
            boot()
        except Exception:
            import traceback
            STATE.mkdir(parents=True, exist_ok=True)
            (STATE / "boot.log").write_text(traceback.format_exc())
            run("notify-send", "-u", "critical", "Theta", f"デスクトップの起動に失敗：{STATE / 'boot.log'}")
            raise
    elif a.cmd == "menu":
        menu()
    elif a.cmd == "search":
        search()
    elif a.cmd == "start":
        start()
    elif a.cmd == "wifi":
        wifi()
    elif a.cmd == "overview":
        overview()
    elif a.cmd == "shell-dir":
        print(SHELL_DIR)
    elif a.cmd == "stage":
        stage()
    elif a.cmd == "bars":
        bars()
    elif a.cmd == "keys":
        keys()
    elif a.cmd == "live":
        set_live(a.mode)
    elif a.cmd == "opacity":
        set_opacity(a.value)
    elif a.cmd == "voice":
        voice()
    elif a.cmd == "core":
        set_core(a.mode)
    elif a.cmd == "windowbar":
        set_windowbar(a.mode)
    elif a.cmd == "key":
        print("保存しました" if ask_key() else "やめました")
    elif a.cmd == "icons":
        generate_icons(a.name, a.limit, a.force, a.only, a.notify, a.model)
    elif a.cmd == "tabs-import":
        tabs_import(a.file)
    elif a.cmd == "render":
        w, h = (int(x) for x in a.size.split("x"))
        render(load_themes()[a.name], Path(a.out), (w, h))
    else:
        ap.print_help()


if __name__ == "__main__":
    main()
