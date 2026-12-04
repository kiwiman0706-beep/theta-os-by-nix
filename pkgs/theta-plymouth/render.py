# Theta OS の起動画面（Plymouth）の絵を作る。デスクトップの SECURED の紋章（shell/AgencyCore.qml）と同じ形。
#   使い方: python3 render.py <出力先> <フォント（Oswald）> <壁紙>
# 動くもの（秒の目盛り・8 つの青い菱形）は小さな部品で出し、script（theta.script）が並べて動かす。
import math, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter

out, f_disp, wall = sys.argv[1:4]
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

# ── 帯の文字（1 文字ずつ円周に。THETA が真上の中央）
ring = "THETA  ·  SECURED  ·  BOOT SEQUENCE  ·  AUTHORIZED PERSONNEL ONLY  ·  "
font = ImageFont.truetype(f_disp, int(RO * 0.105 * SS))
rt = (R1 + R2) / 2
circ = 2 * math.pi * rt
unit_w = font.getlength(ring) / SS * 1.08
reps = max(1, min(4, round(circ / unit_w)))
text = ring * reps
widths = [font.getlength(ch) / SS * 1.08 for ch in text]
k = circ / sum(widths)
ang = -90 - (font.getlength("THETA") / SS * 1.08 * k / rt) * 90 / math.pi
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

# ── 内盤の中身：θ と THETA（時計の代わり）。θ はフォントに頼らず線で描く（Oswald にギリシャ文字が無い）
f_name = ImageFont.truetype(f_disp, int(RI * 0.13 * SS))
def theta(d, dx, dy, col):
    cx, cy = (C + dx) * SS, (C - RI * 0.1 + dy) * SS
    rx, ry, w = RI * 0.19 * SS, RI * 0.30 * SS, RI * 0.055 * SS
    d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], outline=col, width=int(w))
    d.rectangle([cx - rx + w / 2, cy - w * 0.4, cx + rx - w / 2, cy + w * 0.4], fill=col)
glow = big(); theta(ImageDraw.Draw(glow), 0, 0, hexc("#D9B45A", 170))
seal.alpha_composite(glow.filter(ImageFilter.GaussianBlur(10 * SS)))
d = ImageDraw.Draw(seal)
theta(d, 2, 3, (0, 0, 0, 200))
theta(d, 0, 0, hexc("#F2D98E"))
d.text((C * SS, (C + RI * 0.36) * SS), "T H E T A", font=f_name, fill=hexc("#D9B45A"), anchor="mm")
down(seal).save(f"{out}/seal.png")

# ── 光の輪（青。目盛りの外）
halo = big(); hd = ImageDraw.Draw(halo)
for m in (1.32, 1.18, 1.08):
    circle(hd, RO * m, outline=(79, 168, 232, 31), width=6 * SS)
    circle(hd, RO * m, outline=(153, 209, 255, 90), width=int(1.2 * SS))
down(halo).save(f"{out}/halo.png")

# ── 小さな部品
def part(name, w, h, fill, rot=0):
    im = Image.new("RGBA", (w * SS, h * SS)); ImageDraw.Draw(im).rectangle([0, 0, w * SS - 1, h * SS - 1], fill=fill)
    im = im.resize((w, h), Image.LANCZOS)
    if rot: im = im.rotate(rot, expand=True, resample=Image.BICUBIC)
    im.save(f"{out}/{name}.png")
part("diamond", 9, 9, hexc("#4FA8E8"), 45)
part("mark", 8, 8, hexc("#F6E3A1"), 45)
# 目盛り（60 本。5 本ごとに長い）。灯ったものと消えたものを 1 本ずつ回して保存
for i in range(60):
    for state, col in (("on", hexc("#D9B45A")), ("off", hexc("#D9B45A", 64))):
        im = Image.new("RGBA", (S, S))
        w, h = (3, 14) if i % 5 == 0 else (1.5, 7)
        y0 = C - RI + RI * 0.04
        ImageDraw.Draw(im).rectangle([C - w / 2, y0, C + w / 2, y0 + h], fill=col)
        im = im.rotate(-i * 6, center=(C, C), resample=Image.BICUBIC)
        bb = im.getbbox()
        im.crop(bb).save(f"{out}/tick-{state}-{i}.png")
        if state == "on":
            with open(f"{out}/ticks.script", "a") as fh: fh.write(f"tick_x[{i}] = {bb[0]}; tick_y[{i}] = {bb[1]};\n")

# 内盤の半径（script が目盛りの印を回すのに使う）
with open(f"{out}/ticks.script", "a") as fh: fh.write(f"SEAL = {S}; RO = {RO}; RI = {RI};\n")

# ── 背景：ベルベットの壁紙（1920 幅に縮める）
bg = Image.open(wall).convert("RGB")
bg.thumbnail((1920, 1920)); bg.save(f"{out}/bg.png")
