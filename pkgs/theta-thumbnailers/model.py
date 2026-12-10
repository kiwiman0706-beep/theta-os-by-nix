# 3D のモデル（STL・OBJ・PLY・glTF・OFF・3MF）を、斜め上から見た絵にする（色は面の向きで明るさを変える）
# 使い方：python model.py 入力 出力.png 大きさ
import sys
import numpy as np
import trimesh
from PIL import Image, ImageDraw

src, out, size = sys.argv[1], sys.argv[2], int(sys.argv[3] if len(sys.argv) > 3 else 256)
m = trimesh.load(src, force="mesh")
v, f = np.asarray(m.vertices, float), np.asarray(m.faces)
if len(f) == 0:
    sys.exit(1)
if len(f) > 300000:                      # 大きすぎるものは間引く（縮小表示なので十分）
    f = f[np.random.default_rng(0).choice(len(f), 300000, replace=False)]
v = v - (v.min(0) + v.max(0)) / 2
# 斜め上から（Z が上のことが多い STL に合わせ、Y が上なら回す）
if src.lower().endswith((".gltf", ".glb", ".obj")):
    v = v[:, [0, 2, 1]] * [1, -1, 1]
a, b = np.radians(-35), np.radians(55)
rz = np.array([[np.cos(a), -np.sin(a), 0], [np.sin(a), np.cos(a), 0], [0, 0, 1]])
rx = np.array([[1, 0, 0], [0, np.cos(b), -np.sin(b)], [0, np.sin(b), np.cos(b)]])
v = v @ rz.T @ rx.T
tri = v[f]
n = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12
light = np.array([0.3, -0.5, 0.8]); light /= np.linalg.norm(light)
shade = np.clip(np.abs(n @ light), 0, 1) * 0.75 + 0.2
order = np.argsort(tri[:, :, 2].mean(1))  # 奥から描く
S = size * 2
span = max(np.ptp(v[:, 0]), np.ptp(v[:, 1])) or 1
k = S * 0.88 / span
img = Image.new("RGB", (S, S), (236, 238, 242))
d = ImageDraw.Draw(img)
for i in order:
    p = tri[i]
    c = int(255 * shade[i])
    d.polygon([(S / 2 + x * k, S / 2 - y * k) for x, y, _ in p], fill=(int(c * 0.72), int(c * 0.80), c))
img.resize((size, size), Image.LANCZOS).save(out, "PNG")
