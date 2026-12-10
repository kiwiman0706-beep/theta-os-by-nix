# FB2（電子書籍）の表紙を取り出す。使い方：python fb2.py 入力 出力
import base64, re, sys
t = open(sys.argv[1], "rb").read().decode("utf-8", "replace")
m = re.search(r'<coverpage>.*?href="#([^"]+)"', t, re.S)
if not m:
    sys.exit(1)
b = re.search(r'<binary[^>]*id="%s"[^>]*>(.*?)</binary>' % re.escape(m.group(1)), t, re.S)
if not b:
    sys.exit(1)
open(sys.argv[2], "wb").write(base64.b64decode(b.group(1)))
