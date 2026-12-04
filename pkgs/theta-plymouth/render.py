# Theta OS の起動画面（Plymouth）の絵を作る。デスクトップの SECURED の紋章（shell/AgencyCore.qml）と同じ形。
#   使い方: python3 render.py <出力先> <フォント（Oswald）> <壁紙>
# 動くもの（秒の目盛り・8 つの青い菱形）は小さな部品で出し、script（theta.script）が並べて動かす。
import math, sys
from PIL import Image, ImageChops, ImageDraw, ImageFont, ImageFilter

out, f_disp, wall = sys.argv[1:4]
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

seal = big()
# 影
sh = big(); ImageDraw.Draw(sh).polygon(rosette(8, 16), fill=(0, 0, 0, 115))
seal.alpha_composite(sh.filter(ImageFilter.GaussianBlur(6 * SS)))
mask = Image.new("L", (S * SS, S * SS)); ImageDraw.Draw(mask).polygon(rosette(), fill=255)
gold = vgrad([(0, hexc("#FFF4C4")), (.2, hexc("#E9C979")), (.45, hexc("#B8923A")), (.62, hexc("#7A5A20")), (.82, hexc("#C9A24A")), (1, hexc("#F2D98E"))])
seal.paste(gold, (0, 0), mask)
d = ImageDraw.Draw(seal)
d.polygon(rosette(), outline=hexc("#281C08"), width=int(1.5 * SS))
circle(d, R1, fill=hexc("#0A1838"), outline=hexc("#281C08"), width=SS)
circle(d, R1 - 6, outline=hexc("#D9B45A"), width=int(2.5 * SS))
circle(d, R2 + 5, outline=hexc("#D9B45A"), width=int(2.5 * SS))
# 内盤（中心が明るい深い青）
disc = big(); dd = ImageDraw.Draw(disc)
c0, c1, c2 = hexc("#163C78"), hexc("#0B2050"), hexc("#040C22")
for i in range(200, 0, -1):
    t = i / 200
    col = [round(c0[j] + (c1[j] - c0[j]) * t / .55) for j in range(3)] if t < .55 else [round(c1[j] + (c2[j] - c1[j]) * (t - .55) / .45) for j in range(3)]
    circle(dd, RI * t, fill=tuple(col) + (255,))
seal.alpha_composite(disc)

# ── 帯の文字（1 文字ずつ円周に。最初の語が真上の中央。THETA は内盤の見出しにだけ出す）
ring = "SECURED SYSTEM  ·  BOOT SEQUENCE  ·  AUTHORIZED PERSONNEL ONLY  ·  "
font = ImageFont.truetype(f_disp, int(RO * 0.105 * SS))
rt = (R1 + R2) / 2
circ = 2 * math.pi * rt
unit_w = font.getlength(ring) / SS * 1.08
reps = max(1, min(4, round(circ / unit_w)))
text = ring * reps
widths = [font.getlength(ch) / SS * 1.08 for ch in text]
k = circ / sum(widths)
ang = -90 - (font.getlength(ring.split("  ·  ")[0]) / SS * 1.08 * k / rt) * 90 / math.pi
for ch, w in zip(text, widths):
    cw = w * k
    mid = ang + (cw / 2 / rt) * 180 / math.pi
    if ch.strip():
        g = Image.new("RGBA", (int(RO * 0.2 * SS),) * 2)
        gd = ImageDraw.Draw(g)
        gc = g.width / 2
        gd.text((gc + SS, gc + SS), ch, font=font, fill=hexc("#3A2A0C"), anchor="mm")
        gd.text((gc, gc), ch, font=font, fill=hexc("#E9C979"), anchor="mm")
        g = g.rotate(-(mid + 90), resample=Image.BICUBIC)
        r = math.radians(mid)
        seal.alpha_composite(g, (int((C + rt * math.cos(r)) * SS - gc), int((C + rt * math.sin(r)) * SS - gc)))
    ang += (cw / rt) * 180 / math.pi

# 内盤の中は空けておく（起動中は THETA OS と進み具合、ログイン画面では名前とパスワードの欄が入る）
down(seal).save(f"{out}/seal.png")

# ── 金の外輪を走る光（磨いた金に光が回る）。外輪は 72 の歯なので 5° ごとに同じ形：
#    5° ずつ回した 72 枚を作り、起動の画面はそれを順に出す（ログイン画面・デスクトップは 1 枚目を 5° ずつ回す）
NGLINT = 72
gmask = Image.new("L", (S * SS, S * SS)); gm = ImageDraw.Draw(gmask)
gm.polygon(rosette(), fill=255)
gm.ellipse([(C - R1 + 7) * SS, (C - R1 + 7) * SS, (C + R1 - 7) * SS, (C + R1 - 7) * SS], fill=0)
gm.ellipse([(C - R1 + 4) * SS, (C - R1 + 4) * SS, (C + R1 - 4) * SS, (C + R1 - 4) * SS], outline=255, width=int(3 * SS))   # 帯の外の金の線も
gm.ellipse([(C - R2 - 7) * SS, (C - R2 - 7) * SS, (C + R2 + 7) * SS, (C + R2 + 7) * SS], outline=255, width=int(3 * SS))   # 帯の内の金の線も
gmask = gmask.resize((S, S), Image.LANCZOS)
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

# ── 光の輪（青。目盛りの外）
halo = big(); hd = ImageDraw.Draw(halo)
for m in (1.32, 1.18, 1.08):
    circle(hd, RO * m, outline=(79, 168, 232, 31), width=6 * SS)
    circle(hd, RO * m, outline=(153, 209, 255, 90), width=int(1.2 * SS))
down(halo).save(f"{out}/halo.png")

# ── 中央の見出し「THETA OS」（Oswald。字間を空ける）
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
title = spaced("THETA OS", ImageFont.truetype(f_disp, int(RI * 0.20 * SS)), hexc("#E9C979"), RI * 0.05 * SS)
title.resize((title.width // SS, title.height // SS), Image.LANCZOS).save(f"{out}/title.png")

# ── 円形の進み具合（内盤のふち。120 の区切りを 1 つずつ灯す）
NSEG, RR, TH = 120, RI * 0.90, RI * 0.035
def arc(i0, i1, col):
    im = big(); d = ImageDraw.Draw(im)
    box = [(C - RR) * SS, (C - RR) * SS, (C + RR) * SS, (C + RR) * SS]
    d.arc(box, -90 + i0 * 360 / NSEG, -90 + i1 * 360 / NSEG, fill=col, width=int(TH * SS))
    return down(im)
arc(0, NSEG, hexc("#8A6A2A", 110)).save(f"{out}/track.png")   # まだの所：くすんだ金
arc(0, NSEG, hexc("#D9B45A")).save(f"{out}/ring-full.png")
segs = []
for i in range(NSEG):
    im = arc(i, i + 1.15, hexc("#D9B45A"))
    bb = im.getbbox(); im.crop(bb).save(f"{out}/seg-{i}.png"); segs.append((i, bb[0], bb[1]))
hs = int(TH * 3)
ha = Image.new("L", (hs * SS,) * 2); ImageDraw.Draw(ha).ellipse([hs * SS * 0.2, hs * SS * 0.2, hs * SS * 0.8, hs * SS * 0.8], fill=255)
ha = ha.filter(ImageFilter.GaussianBlur(SS * 2.5)).resize((hs, hs), Image.LANCZOS)
head = Image.new("RGBA", (hs, hs), hexc("#F6E3A1")); head.putalpha(ha)   # 色は一面に塗り、透明さだけぼかす（縁が黒くならない）
head.save(f"{out}/head.png")
with open(f"{out}/boot.script", "a") as fh:
    for i, x, y in segs: fh.write(f"seg_x[{i}] = {x}; seg_y[{i}] = {y};\n")
    fh.write(f"NSEG = {NSEG}; RR = {RR};\n")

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
TOPC, BOTC, TABC = (5, 13, 33, 245), (10, 26, 61, 230), (10, 26, 61, 245)
GOLD = hexc("#D9B45A")
def band_top():
    im = Image.new("RGBA", (4, BAND + 2)); im.alpha_composite(vgrad_img(4, BAND, TOPC, BOTC))
    ImageDraw.Draw(im).rectangle([0, BAND, 3, BAND + 1], fill=GOLD[:3] + (230,)); return im
def band_bot():
    im = Image.new("RGBA", (4, BBAND + 1)); im.alpha_composite(vgrad_img(4, BBAND, BOTC, TOPC), (0, 1))
    ImageDraw.Draw(im).rectangle([0, 0, 3, 1], fill=GOLD[:3] + (230,)); return im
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
