"""theta-voice — 声でアプリを起動するための小道具（Theta Home Hatch の声の起動を Linux へ）。

  theta-voice listen          マイクから 1 言聞き取り、JSON を 1 行ずつ出す（オフライン。Vosk）
                              {"state": "download", "pct": 40} / {"state": "listening"} / {"partial": "…"} /
                              {"text": "クロームを開いて", "kana": "くろーむをひらいて"} / {"error": "…"}
  theta-voice readings [--force]
                              入っているアプリの「呼び方」（ひらがな）を Gemini に考えてもらい、
                              ~/.local/state/theta/readings.json に { アプリ ID: [読み…] } で置く

どのアプリかを決めるのはシェル（Voice.qml）。ここは聞き取りと読みの用意だけ。
声はこの PC の中だけで文字にする（外へは送らない）。Gemini に送るのはアプリの名前だけ。
"""
import configparser
import io
import json
import os
import shutil
import subprocess
import sys
import time
import urllib.request
import zipfile
from pathlib import Path

HOME = Path.home()
DATA = Path(os.environ.get("XDG_DATA_HOME", HOME / ".local/share"))
STATE = Path(os.environ.get("XDG_STATE_HOME", HOME / ".local/state")) / "theta"
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME", HOME / ".config")) / "theta"
MODEL_NAME = "vosk-model-small-ja-0.22"            # 48 MB。アプリの名前を聞き取るには十分
MODEL_URL = f"https://alphacephei.com/vosk/models/{MODEL_NAME}.zip"
MODEL_DIR = DATA / "theta" / "vosk" / MODEL_NAME
READINGS = STATE / "readings.json"
TEXT_MODELS = ["gemini-2.5-flash", "gemini-2.5-flash-lite", "gemini-2.0-flash"]


def say(obj):
    print(json.dumps(obj, ensure_ascii=False), flush=True)


# ── 聞き取り
def ensure_model():
    if (MODEL_DIR / "am").is_dir():
        return
    MODEL_DIR.parent.mkdir(parents=True, exist_ok=True)
    say({"state": "download", "pct": 0})
    buf = io.BytesIO()
    with urllib.request.urlopen(MODEL_URL, timeout=60) as r:
        total = int(r.headers.get("Content-Length") or 0)
        last = -1
        while True:
            chunk = r.read(1 << 16)
            if not chunk:
                break
            buf.write(chunk)
            if total:
                pct = buf.tell() * 100 // total
                if pct // 10 != last // 10:
                    say({"state": "download", "pct": pct})
                    last = pct
    tmp = MODEL_DIR.parent / (MODEL_NAME + ".part")
    shutil.rmtree(tmp, ignore_errors=True)
    with zipfile.ZipFile(buf) as z:
        z.extractall(tmp)
    inner = tmp / MODEL_NAME
    shutil.rmtree(MODEL_DIR, ignore_errors=True)
    (inner if inner.is_dir() else tmp).rename(MODEL_DIR)
    shutil.rmtree(tmp, ignore_errors=True)


def to_kana(text):
    import pykakasi
    return "".join(x["hira"] for x in pykakasi.kakasi().convert(text))


def listen(limit=7.0, quiet=3.0):
    ensure_model()
    from vosk import KaldiRecognizer, Model, SetLogLevel
    SetLogLevel(-1)
    rec = KaldiRecognizer(Model(str(MODEL_DIR)), 16000)
    mic = subprocess.Popen(["pw-record", "--rate", "16000", "--channels", "1", "--format", "s16", "-"],
                           stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
    say({"state": "listening"})
    start = time.monotonic()
    heard_at = None
    text = ""
    try:
        while time.monotonic() - start < limit:
            data = mic.stdout.read(3200)  # 0.1 秒
            if not data:
                break
            if rec.AcceptWaveform(data):
                text = json.loads(rec.Result()).get("text", "")
                if text.strip():
                    break
            else:
                p = json.loads(rec.PartialResult()).get("partial", "")
                if p:
                    heard_at = heard_at or time.monotonic()
                    say({"partial": p.replace(" ", "")})
            if heard_at is None and time.monotonic() - start > quiet:
                break  # 何も言わなかった
        if not text.strip():
            text = json.loads(rec.FinalResult()).get("text", "")
    finally:
        mic.terminate()
    text = text.replace(" ", "")
    say({"text": text, "kana": to_kana(text) if text else ""})


# ── 呼び方（Gemini）
def gemini_key():
    if os.environ.get("GEMINI_API_KEY"):
        return os.environ["GEMINI_API_KEY"]
    try:
        return (CONFIG / "gemini.key").read_text().strip() or None
    except OSError:
        return None


def apps():
    dirs = [DATA] + [Path(p) for p in os.environ.get("XDG_DATA_DIRS", "/run/current-system/sw/share").split(":") if p]
    seen = {}
    for d in dirs:
        appdir = d / "applications"
        if not appdir.is_dir():
            continue
        for f in appdir.rglob("*.desktop"):
            app_id = str(f.relative_to(appdir)).replace("/", "-").removesuffix(".desktop")
            if app_id in seen:
                continue
            cp = configparser.ConfigParser(interpolation=None, strict=False)
            try:
                cp.read(f, encoding="utf-8")
                e = cp["Desktop Entry"]
            except (configparser.Error, KeyError, UnicodeDecodeError):
                continue
            if e.get("NoDisplay", "false").lower() == "true" or e.get("Type", "Application") != "Application":
                continue
            seen[app_id] = e.get("Name[ja]") or e.get("Name", app_id)
    return seen


def ask_gemini(key, batch):
    lines = "\n".join(f"{k}\t{name}" for k, name in batch.items())
    ask = ("パソコンのアプリの一覧です（キーと名前をタブで区切り）。日本の人が声でそのアプリを呼ぶときの読み方を、"
           "ひらがなで 1〜4 個ずつ考えてください。英語の名前は日本での読み方（例 Gemini → じぇみに、じぇみない。Slack → すらっく）、"
           "よく使われる略し方・言い換えも（例 YouTube → ゆーちゅーぶ、ようつべ。Visual Studio Code → ぶいえすこーど）。"
           "漢字の名前はその読み。キーはそのまま返してください。\n\n" + lines)
    body = json.dumps({
        "contents": [{"parts": [{"text": ask}]}],
        "generationConfig": {"responseMimeType": "application/json", "responseSchema": {
            "type": "ARRAY", "items": {"type": "OBJECT", "properties": {
                "key": {"type": "STRING"}, "readings": {"type": "ARRAY", "items": {"type": "STRING"}}}}}},
    }).encode()
    last = None
    for m in TEXT_MODELS:
        req = urllib.request.Request(
            f"https://generativelanguage.googleapis.com/v1beta/models/{m}:generateContent",
            data=body, headers={"Content-Type": "application/json", "x-goog-api-key": key}, method="POST")
        try:
            with urllib.request.urlopen(req, timeout=120) as r:
                d = json.load(r)
            text = d["candidates"][0]["content"]["parts"][0]["text"]
            return json.loads(text)
        except Exception as e:  # 次のモデルで
            last = e
    raise RuntimeError(f"Gemini: {last}")


def is_kana(s):
    return all("ぁ" <= c <= "ゖ" or c in "ー " for c in s)


def readings(force=False):
    key = gemini_key()
    if not key:
        say({"error": "Gemini の API キーがありません（Super+T →「Gemini の API キーを入れる」）"})
        return 1
    have = {}
    if READINGS.exists() and not force:
        try:
            have = json.loads(READINGS.read_text())
        except ValueError:
            have = {}
    todo = {k: v for k, v in apps().items() if k not in have}
    items = list(todo.items())
    for i in range(0, len(items), 60):
        batch = dict(items[i:i + 60])
        say({"state": "readings", "done": i, "total": len(items)})
        for o in ask_gemini(key, batch):
            k = o.get("key")
            if k not in batch:
                continue
            r = [x.strip() for x in o.get("readings") or [] if x.strip() and is_kana(x.strip())]
            have[k] = list(dict.fromkeys(r))[:4]
        READINGS.parent.mkdir(parents=True, exist_ok=True)
        READINGS.write_text(json.dumps(have, ensure_ascii=False, indent=1))
    say({"state": "readings", "done": len(items), "total": len(items)})
    return 0


def main(argv):
    cmd = argv[1] if len(argv) > 1 else ""
    try:
        if cmd == "listen":
            listen()
        elif cmd == "readings":
            return readings("--force" in argv)
        else:
            sys.stderr.write(__doc__)
            return 2
    except Exception as e:
        say({"error": str(e)})
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
