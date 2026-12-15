# Theta OS の起動画面（Plymouth）の絵を作る。紋章はカドゥケウスの絵（assets/seal/secured.png）。ログイン画面（shell/BootScene.qml）も同じ絵を使う。
#   使い方: python3 render.py <出力先> <フォント（Oswald）> <壁紙> <紋章の絵（assets/seal/secured.png）>
# 動くもの（秒の目盛り・8 つの青い菱形）は小さな部品で出し、script（theta.script）が並べて動かす。
import math, sys
from PIL import Image, ImageChops, ImageDraw, ImageFont, ImageFilter

out, f_disp, wall, seal_src = sys.argv[1:5]
import os
if os.path.exists(f"{out}/boot.script"): os.remove(f"{out}/boot.script")
S = 1200                 # 絵の一辺（画面の高さに合わせて script が縮める）
C = S / 2
RO = S * 0.355           # 外輪の半径（光の輪 1.32 倍まで入る大きさ）
R1, R2 = RO * 0.91, RO * 0.70
RI = R2 - 4
SS = 3                   # なめらかにするため 3 倍で描いて縮める

def hexc(h, a=255):
    h = h.lstrip("#"); return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (a,)

def big(): return Image.new("RGBA", (S * SS, S * SS), (0, 0, 0, 0))
def down(im): return im.resize((S, S), Image.LANCZOS)
def circle(d, r, **kw):
    d.ellipse([(C - r) * SS, (C - r) * SS, (C + r) * SS, (C + r) * SS], **kw)

# ── 金の外輪（72 のギザギザ）
def rosette(dx=0, dy=0):
    pts, n = [], 72
    for i in range(n * 2):
        rr = RO if i % 2 == 0 else RO * 0.955
        a = math.pi * i / n
        pts.append(((C + dx + rr * math.cos(a)) * SS, (C + dy + rr * math.sin(a)) * SS))
    return pts

def vgrad(stops):
    g = Image.new("RGBA", (1, S * SS))
    top, bot = (C - RO) * SS, (C + RO) * SS
    for y in range(S * SS):
        t = min(1, max(0, (y - top) / (bot - top)))
        for i in range(len(stops) - 1):
            p0, c0 = stops[i]; p1, c1 = stops[i + 1]
            if p0 <= t <= p1:
                k = (t - p0) / (p1 - p0 or 1)
                g.putpixel((0, y), tuple(round(c0[j] + (c1[j] - c0[j]) * k) for j in range(4)))
                break
    return g.resize((S * SS, S * SS))

# ── 紋章：カドゥケウスの絵（assets/seal/secured.png。背景を抜いた正方形）を、外輪の半径が RO になるよう置く
emblem = Image.open(seal_src).convert("RGBA")
er = emblem.width * 0.498                     # 絵の中の外輪の半径（正方形の一辺の約半分）
k = RO / er * SS
emblem = emblem.resize((int(emblem.width * k), int(emblem.height * k)), Image.LANCZOS)
seal = big()
sh = Image.new("RGBA", seal.size); a = emblem.getchannel("A").point(lambda v: int(v * 0.5))
shadow = Image.new("RGBA", emblem.size, (0, 0, 0, 255)); shadow.putalpha(a)
sh.alpha_composite(shadow, (int(C * SS - emblem.width / 2 + 8 * SS), int(C * SS - emblem.height / 2 + 16 * SS)))
seal.alpha_composite(sh.filter(ImageFilter.GaussianBlur(6 * SS)))
seal.alpha_composite(emblem, (int(C * SS - emblem.width / 2), int(C * SS - emblem.height / 2)))
down(seal).save(f"{out}/seal.png")

# ── 金の外輪を走る光（磨いた金に光が回る）。外輪の内側の金の輪（円）にだけ光を当てるので、回しても形がずれない：
#    5° ずつ回した 72 枚を作り、起動の画面はそれを順に出す（ログイン画面は 1 枚目を 5° ずつ回す）
NGLINT = 72
gmask = Image.new("L", (S * SS, S * SS)); gm = ImageDraw.Draw(gmask)
circle(gm, RO * 0.955, fill=255)
circle(gm, RO * 0.86, fill=0)
gmask = ImageChops.multiply(gmask, seal.getchannel("A")).resize((S, S), Image.LANCZOS)
light = Image.new("L", (S, S)); lp = light.load()
for y in range(S):
    for x in range(S):
        a = math.degrees(math.atan2(y - C, x - C)) + 90          # 真上が 0
        a = (a + 180) % 360 - 180
        lp[x, y] = int(255 * math.exp(-(a / 15) ** 2))
alpha = ImageChops.multiply(light, gmask)
glint = Image.new("RGBA", (S, S), (255, 250, 228, 0)); glint.putalpha(alpha)
# きらめき（光の先。柔らかい光の玉に、先が細る 4 本の筋）
L = int(RO * 0.22); sp = Image.new("RGBA", (L * 2 * SS,) * 2); sd = ImageDraw.Draw(sp); sc = L * SS
sd.ellipse([sc - 26 * SS, sc - 26 * SS, sc + 26 * SS, sc + 26 * SS], fill=(255, 236, 180, 120))
sp = sp.filter(ImageFilter.GaussianBlur(14 * SS)); sd = ImageDraw.Draw(sp)
for ang, ln, wd in ((0, 1.0, 3.2), (90, 1.0, 3.2), (45, 0.45, 2.0), (135, 0.45, 2.0)):
    r = math.radians(ang); ca, sa = math.cos(r), math.sin(r)
    l_, w_ = sc * ln, wd * SS
    sd.polygon([(sc + ca * l_, sc + sa * l_), (sc - sa * w_, sc + ca * w_), (sc - ca * l_, sc - sa * l_), (sc + sa * w_, sc - ca * w_)], fill=(255, 252, 236, 230))
sd.ellipse([sc - 6 * SS, sc - 6 * SS, sc + 6 * SS, sc + 6 * SS], fill=(255, 255, 250, 255))
sp = sp.filter(ImageFilter.GaussianBlur(SS * 0.8)).resize((L * 2, L * 2), Image.LANCZOS)
glint.alpha_composite(sp, (int(C - L), int(C - RO * 0.975 - L)))
glint.save(f"{out}/glint.png")
with open(f"{out}/boot.script", "a") as fh:
    for k in range(NGLINT):
        g = glint.rotate(-k * 360 / NGLINT, center=(C, C), resample=Image.BICUBIC)
        bb = g.getbbox(); g.crop(bb).save(f"{out}/glint-{k}.png")
        fh.write(f"gl_x[{k}] = {bb[0]}; gl_y[{k}] = {bb[1]};\n")
    fh.write(f"NGLINT = {NGLINT};\n")

# ── 光の輪（青。紋章の外。下の文字にかからないよう 2 本）
halo = big(); hd = ImageDraw.Draw(halo)
for m in (1.16, 1.07):
    circle(hd, RO * m, outline=(79, 168, 232, 31), width=6 * SS)
    circle(hd, RO * m, outline=(153, 209, 255, 90), width=int(1.2 * SS))
down(halo).save(f"{out}/halo.png")

# ── 画面ロック（hyprlock）の紋章：光の輪＋紋章＋外輪の光を 1 枚に（theta-theme が hyprlock.conf に置く）
lock = down(halo); lock.alpha_composite(down(seal)); lock.alpha_composite(glint)
lock = lock.crop(lock.getbbox()); lock.thumbnail((640, 640), Image.LANCZOS); lock.save(f"{out}/lock-seal.png")

# ── 紋章の下の見出し「THETA TERMINAL」と、警告の札（⚠ と注意書き）
def spaced(text, font, fill, track):
    w = sum(font.getlength(ch) for ch in text) + track * (len(text) - 1)
    asc, desc = font.getmetrics()
    im = Image.new("RGBA", (int(w) + 8, asc + desc + 8)); d = ImageDraw.Draw(im)
    x = 4
    for ch in text:
        d.text((x + 2, 6), ch, font=font, fill=(0, 0, 0, 160))
        d.text((x, 4), ch, font=font, fill=fill)
        x += font.getlength(ch) + track
    return im
title = spaced("THETA  TERMINAL", ImageFont.truetype(f_disp, int(RO * 0.13 * SS)), hexc("#E9C979"), RO * 0.03 * SS)
title.resize((title.width // SS, title.height // SS), Image.LANCZOS).save(f"{out}/title.png")

def warn_icon(h):
    im = Image.new("RGBA", (int(h * 1.15) * SS, h * SS)); d = ImageDraw.Draw(im)
    W2, H2 = im.size
    d.polygon([(W2 / 2, SS), (W2 - SS, H2 - SS), (SS, H2 - SS)], outline=hexc("#D9B45A"), width=int(2 * SS))
    f = ImageFont.truetype(f_disp, int(h * 0.62 * SS))
    d.text((W2 / 2, H2 * 0.66), "!", font=f, fill=hexc("#D9B45A"), anchor="mm")
    return im.resize((W2 // SS, H2 // SS), Image.LANCZOS)
NOTE = ["THIS IS A SECURED SYSTEM.  AUTHORIZED USE ONLY.",
        "ALL ACTIVITY ON THIS DEVICE STAYS ON THIS DEVICE  ·  NOTHING IS SENT WITHOUT YOUR CONSENT."]
nf = ImageFont.truetype(f_disp, int(15 * SS))
lines = [spaced(t, nf, hexc("#AEB7CC"), 1.5 * SS) for t in NOTE]
ic = warn_icon(34)
tw = max(l.width for l in lines) // SS
note = Image.new("RGBA", (tw + ic.width * 2 + 48, 48))
for n, l in enumerate(lines):
    l = l.resize((l.width // SS, l.height // SS), Image.LANCZOS)
    note.alpha_composite(l, ((note.width - l.width) // 2, 2 + n * 22))
note.alpha_composite(ic, (0, 7)); note.alpha_composite(ic, (note.width - ic.width, 7))
note.save(f"{out}/notice.png")

# ── 横の進み具合（見出しの下）。地と金の 2 枚を、script が幅を変えて使う
part_w = 8
Image.new("RGBA", (part_w, 4), hexc("#8A6A2A", 110)).save(f"{out}/bar-track.png")
Image.new("RGBA", (part_w, 4), hexc("#D9B45A")).save(f"{out}/bar-fill.png")
hs = 18
ha = Image.new("L", (hs * SS,) * 2); ImageDraw.Draw(ha).ellipse([hs * SS * 0.2, hs * SS * 0.2, hs * SS * 0.8, hs * SS * 0.8], fill=255)
ha = ha.filter(ImageFilter.GaussianBlur(SS * 2.5)).resize((hs, hs), Image.LANCZOS)
head = Image.new("RGBA", (hs, hs), hexc("#F6E3A1")); head.putalpha(ha)
head.save(f"{out}/head.png")

def part(name, w, h, fill, rot=0):
    im = Image.new("RGBA", (w * SS, h * SS)); ImageDraw.Draw(im).rectangle([0, 0, w * SS - 1, h * SS - 1], fill=fill)
    im = im.resize((w, h), Image.LANCZOS)
    if rot: im = im.rotate(rot, expand=True, resample=Image.BICUBIC)
    im.save(f"{out}/{name}.png")
part("diamond", 9, 9, hexc("#4FA8E8"), 45)

# ── 上下のバー（中身の無い形だけ。シェルの AgencyBar・AgencyDock と同じ寸法、論理の px）
BAND, TABH, SLOPE, BBAND, BTOP = 46, 56, 26, 44, 10
def vgrad_img(w, h, top, bot):
    im = Image.new("RGBA", (w, h))
    for y in range(h):
        t = y / max(1, h - 1)
        im.paste(tuple(round(top[j] + (bot[j] - top[j]) * t) for j in range(4)), (0, y, w, y + 1))
    return im
TOPC, BOTC, TABC = (1, 4, 11, 250), (4, 9, 23, 245), (4, 9, 23, 250)
GOLD = hexc("#D9B45A"); TRIM = hexc("#7E1F2C")   # シェルの AgencyBar・AgencyDock と同じ色（バーガンディの縁）
def band_top():
    im = Image.new("RGBA", (4, BAND + 2)); im.alpha_composite(vgrad_img(4, BAND, TOPC, BOTC))
    d = ImageDraw.Draw(im); d.rectangle([0, BAND, 3, BAND + 1], fill=GOLD[:3] + (230,)); d.rectangle([0, BAND - 4, 3, BAND - 3], fill=TRIM); return im
def band_bot():
    im = Image.new("RGBA", (4, BBAND + 1)); im.alpha_composite(vgrad_img(4, BBAND, BOTC, TOPC), (0, 1))
    d = ImageDraw.Draw(im); d.rectangle([0, 0, 3, 1], fill=GOLD[:3] + (230,)); d.rectangle([0, 4, 3, 5], fill=TRIM); return im
def tab(w, top):
    W, H2 = w + SLOPE * 2, (TABH + 2) if top else (BBAND + BTOP + 1)
    im = Image.new("RGBA", (W * SS, H2 * SS)); d = ImageDraw.Draw(im)
    if top:
        im.alpha_composite(vgrad_img(W * SS, BAND * SS, TOPC, BOTC))
        pts = [(0, BAND), (SLOPE, TABH), (SLOPE + w, TABH), (W, BAND)]
    else:
        im.alpha_composite(vgrad_img(W * SS, BBAND * SS, BOTC, TOPC), (0, BTOP * SS))
        pts = [(0, BTOP), (SLOPE, 0), (SLOPE + w, 0), (W, BTOP)]
    pts = [(x * SS, (y + (1 if not top else 0)) * SS) for x, y in pts]
    d.polygon(pts, fill=TABC)
    d.line(pts, fill=GOLD, width=int(1.5 * SS))
    dy = -4 if top else 4
    d.line([(x + (-1.5 if i < 2 else 1.5) * SS * (1 if i in (1, 2) else 0), y + dy * SS) for i, (x, y) in enumerate(pts)], fill=TRIM, width=int(2 * SS))
    return im.resize((W, H2), Image.LANCZOS)
band_top().save(f"{out}/band-top.png"); band_bot().save(f"{out}/band-bot.png")
for w in (520, 400): tab(w, True).save(f"{out}/tab-top-{w}.png")
for w in (312, 240): tab(w, False).save(f"{out}/tab-bot-{w}.png")

# 紋章の大きさ（script とログイン画面が同じ所に置くため）
with open(f"{out}/boot.script", "a") as fh: fh.write(f"SEAL = {S}; RO = {RO}; RI = {RI};\n")

# ── 背景：デスクトップと同じ、ベルベットの写真を SECURED の色（themes/secured.json の grade）に寄せたもの
def grade(img, stops, amount):
    cols = [hexc(x) for x in stops]; lut = [[], [], []]
    for i in range(256):
        k = i / 255 * (len(cols) - 1); j = min(int(k), len(cols) - 2); f = k - j
        for ch in range(3): lut[ch].append(round(cols[j][ch] + (cols[j + 1][ch] - cols[j][ch]) * f))
    lum = img.convert("L")
    mapped = Image.merge("RGB", [lum.point(lut[i]) for i in range(3)])
    return Image.blend(img, mapped, amount)
bg = Image.open(wall).convert("RGB")
bg.thumbnail((1920, 1920))
grade(bg, ["#020814", "#071330", "#0E2860", "#2456A8"], 0.85).save(f"{out}/bg.png")
