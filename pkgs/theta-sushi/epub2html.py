# EPUB を、1 枚の HTML にする（Space のプレビュー Sushi が、Web の画面で本文を見せるため）
# 使い方：python epub2html.py 本.epub → 出来た index.html の場所を 1 行で出す
# 中身は ~/.cache/theta/epub-preview/<本ごとの印>/ に取り出す（同じ本は 2 回目から すぐ）
import hashlib, html, os, re, shutil, sys, zipfile
from posixpath import dirname, join, normpath, relpath
from xml.etree import ElementTree as ET

src = sys.argv[1]
st = os.stat(src)
key = hashlib.sha1(f"{os.path.abspath(src)}|{st.st_size}|{st.st_mtime_ns}".encode()).hexdigest()[:16]
base = os.path.join(os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache"), "theta", "epub-preview")
out = os.path.join(base, key)
index = os.path.join(out, "index.html")
if os.path.exists(index):
    print(index)
    sys.exit(0)

# 古いものは 20 冊ぶんだけ残す
os.makedirs(base, exist_ok=True)
old = sorted((os.path.join(base, d) for d in os.listdir(base)), key=os.path.getmtime)
for d in old[:-20]:
    shutil.rmtree(d, ignore_errors=True)

z = zipfile.ZipFile(src)
names = set(z.namelist())
tmp = out + ".part"
shutil.rmtree(tmp, ignore_errors=True)
os.makedirs(tmp)
for n in z.namelist():                       # 外に出るような名前（../）は取り出さない
    p = normpath(n)
    if p.startswith("..") or p.startswith("/") or n.endswith("/"):
        continue
    os.makedirs(os.path.join(tmp, dirname(p)), exist_ok=True)
    with open(os.path.join(tmp, p), "wb") as f:
        f.write(z.read(n))

ns = {"c": "urn:oasis:names:tc:opendocument:xmlns:container", "o": "http://www.idpf.org/2007/opf", "dc": "http://purl.org/dc/elements/1.1/"}
opf = ET.fromstring(z.read("META-INF/container.xml")).find(".//c:rootfile", ns).get("full-path")
root = ET.fromstring(z.read(opf))
odir = dirname(opf)
items = {i.get("id"): i for i in root.iter("{%s}item" % ns["o"])}
title = (root.findtext(".//dc:title", default="", namespaces=ns) or os.path.basename(src)).strip()
vertical = (root.find(".//o:spine", ns).get("page-progression-direction") == "rtl")

def fix(m, here):
    attr, q, url = m.group(1), m.group(2), m.group(3)
    if re.match(r"^[a-z]+:|^#|^/", url, re.I):
        return m.group(0)
    path, _, frag = url.partition("#")
    target = normpath(join(dirname(here), path))
    return f'{attr}={q}{target}{"#" + frag if frag else ""}{q}'

head, body = [], []
for ref in root.find(".//o:spine", ns).iter("{%s}itemref" % ns["o"]):
    it = items.get(ref.get("idref"))
    if it is None:
        continue
    here = normpath(join(odir, it.get("href")))
    if here not in names:
        continue
    t = z.read(here).decode("utf-8", "replace")
    t = re.sub(r'\b((?:xlink:)?href|src)=(["\'])(.*?)\2', lambda m: fix(m, here), t)
    for l in re.findall(r"<link[^>]+stylesheet[^>]*>|<style.*?</style>", t, re.S | re.I):
        if l not in head:
            head.append(l)
    b = re.search(r"<body[^>]*>(.*)</body>", t, re.S | re.I)
    body.append(f'<section class="theta-chapter">{b.group(1) if b else ""}</section>')

page = f"""<!doctype html><html><head><meta charset="utf-8"><title>{html.escape(title)}</title>
{chr(10).join(head)}
<style>
  body {{ max-width: 46em; margin: 2em auto; padding: 0 1.5em; line-height: 1.8; font-family: "Noto Serif CJK JP", serif; }}
  img, svg {{ max-width: 100%; height: auto; }}
  .theta-chapter + .theta-chapter {{ border-top: 1px solid #ccc; margin-top: 3em; padding-top: 2em; }}
  {"html { writing-mode: vertical-rl; } body { max-width: none; max-height: 40em; margin: auto 2em; }" if vertical else ""}
</style></head><body>
{chr(10).join(body)}
</body></html>"""
with open(os.path.join(tmp, "index.html"), "w", encoding="utf-8") as f:
    f.write(page)
shutil.rmtree(out, ignore_errors=True)
os.rename(tmp, out)
print(index)
