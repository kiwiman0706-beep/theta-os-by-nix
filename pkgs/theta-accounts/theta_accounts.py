"""theta-accounts — GNOME オンラインアカウント（GOA）でログインした Google などの予定とメールを、
シェル（Quickshell）が読める JSON で出す小さな道具。

  theta-accounts              アカウントの追加・削除の窓を開く
  theta-accounts status       つながっているアカウント
  theta-accounts events A B   A〜B（UNIX 秒）の予定（繰り返しは展開して 1 回ずつ。手元に同期してある分をすぐ返す）
  theta-accounts sync         予定と連絡先を Google などと同期する（時間がかかるので、シェルが裏で時々動かす）
  theta-accounts mail [N]     受信トレイの未読（各アカウント新しい順に N 件）
  theta-accounts contacts     連絡先（Google 連絡先など。顔写真は ~/.cache/theta/faces に置く）
  theta-accounts extract      クリップボードの文章か画像（名刺など）から、Gemini で連絡先を読み取る（保存はしない）
  theta-accounts add-contact JSON  連絡先を 1 件足す（Google 連絡先へ。無ければこの PC の連絡先へ）

鍵やパスワードはここでは持たない。トークンは GOA が鍵束（gnome-keyring）から出し、使い捨てる。
"""
import email.header
import email.utils
import imaplib
import json
import os
import re
import sys
import time
from pathlib import Path

import gi

GOA_GTK = "@goagtk@"
# evolution-data-server に「つながるまで待たない」と伝える値（(guint32) -1）。0 は「ずっと待つ」になるので使わない。
# 待つと、暦・連絡帳 1 つにつき最大で待ち時間ぶん遅れる（前は 10 秒ずつ待って、月を変えるたびに遅かった）
NO_WAIT = 0xFFFFFFFF


def out(obj):
    sys.stdout.write(json.dumps(obj, ensure_ascii=False))
    sys.stdout.write("\n")


def goa_client():
    gi.require_version("Goa", "1.0")
    from gi.repository import Goa
    return Goa.Client.new_sync(None)


# ── アカウント
def status():
    accounts = []
    for obj in goa_client().get_accounts():
        acc = obj.get_account()
        accounts.append({
            "provider": acc.props.provider_name,
            "identity": acc.props.presentation_identity,
            "calendar": obj.get_calendar() is not None and not acc.props.calendar_disabled,
            "mail": obj.get_mail() is not None and not acc.props.mail_disabled,
            "contacts": obj.get_contacts() is not None and not acc.props.contacts_disabled,
            "attention": bool(acc.props.attention_needed),
        })
    out({"accounts": accounts})


# ── 予定（evolution-data-server が GOA のカレンダーを同期して持っている）
def _time(t):
    """ICalGLib.Time → (UNIX 秒, 終日か)"""
    from gi.repository import ICalGLib
    if t.is_date():
        return int(time.mktime((t.get_year(), t.get_month(), t.get_day(), 0, 0, 0, 0, 0, -1))), True
    z = t.get_timezone()
    if z is None and not t.is_utc():  # 時差の書かれていない「その土地の時刻」
        return int(time.mktime((t.get_year(), t.get_month(), t.get_day(),
                                t.get_hour(), t.get_minute(), t.get_second(), 0, 0, -1))), False
    return int(t.as_timet_with_zone(z or ICalGLib.Timezone.get_utc_timezone())), False


def events(start, end):
    gi.require_version("EDataServer", "1.2")
    gi.require_version("ECal", "2.0")
    gi.require_version("ICalGLib", "3.0")
    from concurrent.futures import ThreadPoolExecutor
    from gi.repository import ECal, EDataServer

    reg = EDataServer.SourceRegistry.new_sync(None)

    def one(src):
        """1 つの暦。つながるのを待たず（0 秒）、手元に同期してある分を読む。同期は evolution-data-server が裏でする"""
        ext = src.get_extension(EDataServer.SOURCE_EXTENSION_CALENDAR)
        cal = {"uid": src.get_uid(), "name": src.get_display_name(), "color": ext.get_color() or "",
               "account": _account_of(reg, src)}
        found = []
        try:
            client = ECal.Client.connect_sync(src, ECal.ClientSourceType.EVENTS, NO_WAIT, None)
        except Exception as e:  # つながらない暦は飛ばす
            cal["error"] = str(e)
            return cal, found

        def take(icomp, istart, iend, *_):
            s, all_day = _time(istart)
            e, _ = _time(iend) if iend else (s, all_day)
            ev = {
                "title": icomp.get_summary() or "",
                "location": icomp.get_location() or "",
                "start": s, "end": max(e, s), "allDay": all_day,
                "calendar": cal["name"], "cal": cal["uid"], "color": cal["color"],
            }
            if all_day:  # 終日は時刻にせず日付で渡す（時差に左右されない）
                ev["date"] = "%04d-%02d-%02d" % (istart.get_year(), istart.get_month(), istart.get_day())
                if iend:
                    ev["endDate"] = "%04d-%02d-%02d" % (iend.get_year(), iend.get_month(), iend.get_day())
            found.append(ev)
            return True

        client.generate_instances_sync(start, end, None, take)
        return cal, found

    srcs = reg.list_enabled(EDataServer.SOURCE_EXTENSION_CALENDAR)
    calendars, found = [], []
    with ThreadPoolExecutor(max_workers=max(1, min(8, len(srcs)))) as ex:
        for cal, evs in ex.map(one, srcs):
            calendars.append(cal)
            found += evs
    found.sort(key=lambda x: (x["start"], not x["allDay"], x["title"]))
    out({"calendars": calendars, "events": found, "start": start, "end": end})


def sync():
    """暦と連絡帳を、それぞれの相手（Google など）と同期する。1 つにつき 30 秒まで待つ。並べて動かす"""
    gi.require_version("EDataServer", "1.2")
    gi.require_version("ECal", "2.0")
    _books_ready()
    from concurrent.futures import ThreadPoolExecutor
    from gi.repository import EBook, ECal, EDataServer
    reg = EDataServer.SourceRegistry.new_sync(None)
    jobs = [(s, "cal") for s in reg.list_enabled(EDataServer.SOURCE_EXTENSION_CALENDAR)]
    jobs += [(s, "book") for s in reg.list_enabled(EDataServer.SOURCE_EXTENSION_ADDRESS_BOOK)]

    def one(job):
        src, kind = job
        try:
            c = (ECal.Client.connect_sync(src, ECal.ClientSourceType.EVENTS, 30, None) if kind == "cal"
                 else EBook.BookClient.connect_sync(src, 30, None))
            if c.check_refresh_supported():
                c.refresh_sync(None)
            return {"name": src.get_display_name(), "ok": True}
        except Exception as e:
            return {"name": src.get_display_name(), "error": str(e)}

    with ThreadPoolExecutor(max_workers=max(1, min(8, len(jobs)))) as ex:
        res = list(ex.map(one, jobs))
    out({"synced": res})


def _account_of(reg, src):
    """暦や連絡帳が、どのアカウント（Google の名前など）のものか"""
    try:
        p = reg.ref_source(src.get_parent()) if src.get_parent() else None
        return p.get_display_name() if p else ""
    except Exception:
        return ""


# ── メール（IMAP。Google は OAuth のトークンで、それ以外は GOA が預かるパスワードで入る）
def _hdr(v):
    if not v:
        return ""
    parts = []
    for text, enc in email.header.decode_header(v):
        parts.append(text.decode(enc or "utf-8", "replace") if isinstance(text, bytes) else text)
    return re.sub(r"\s+", " ", "".join(parts)).strip()


def _imap(obj):
    m = obj.get_mail()
    host, user = m.props.imap_host, m.props.imap_user_name
    if m.props.imap_use_ssl:
        imap = imaplib.IMAP4_SSL(host, timeout=20)
    else:
        imap = imaplib.IMAP4(host, timeout=20)
        if m.props.imap_use_tls:
            imap.starttls()
    o2 = obj.get_oauth2_based()
    if o2 is not None:
        token, _ = o2.call_get_access_token_sync(None)
        imap.authenticate("XOAUTH2", lambda _: f"user={user}\x01auth=Bearer {token}\x01\x01".encode())
    else:
        pw = obj.get_password_based().call_get_password_sync("imap-password", None)
        imap.login(user, pw)
    return imap, host


def mail(limit):
    result = []
    for obj in goa_client().get_accounts():
        acc = obj.get_account()
        if obj.get_mail() is None or acc.props.mail_disabled:
            continue
        who = obj.get_mail().props.email_address or acc.props.presentation_identity
        entry = {"account": who, "provider": acc.props.provider_name, "unread": 0, "messages": []}
        try:
            imap, host = _imap(obj)
            gmail = host.endswith("gmail.com")
            imap.select("INBOX", readonly=True)
            _, data = imap.uid("SEARCH", None, "UNSEEN")
            uids = data[0].split()
            entry["unread"] = len(uids)
            pick = uids[-limit:][::-1]
            if pick:
                items = "(INTERNALDATE BODY.PEEK[HEADER.FIELDS (FROM SUBJECT DATE)]" + (" X-GM-MSGID)" if gmail else ")")
                _, rows = imap.uid("FETCH", b",".join(pick), items)
                for row in rows:
                    if not isinstance(row, tuple):
                        continue
                    meta, raw = row[0].decode(), row[1]
                    msg = email.message_from_bytes(raw)
                    name, addr = email.utils.parseaddr(_hdr(msg.get("From")))
                    when = email.utils.parsedate_to_datetime(msg.get("Date")) if msg.get("Date") else None
                    m = re.search(r"X-GM-MSGID (\d+)", meta)
                    uid = re.search(r"UID (\d+)", meta)
                    entry["messages"].append({
                        "uid": int(uid.group(1)) if uid else 0,
                        "from": name or addr, "address": addr,
                        "subject": _hdr(msg.get("Subject")),
                        "date": int(when.timestamp()) if when else 0,
                        "url": f"https://mail.google.com/mail/u/{who}/#all/{int(m.group(1)):x}" if m else "",
                    })
                entry["messages"].sort(key=lambda x: -x["date"])
            imap.logout()
            if gmail:
                entry["inbox"] = f"https://mail.google.com/mail/u/{who}/#inbox"
        except Exception as e:
            entry["error"] = str(e)
        result.append(entry)
    out({"accounts": result})


# ── 連絡先（evolution-data-server が GOA の Google 連絡先を同期して持っている）
def _books_ready():
    gi.require_version("EDataServer", "1.2")
    gi.require_version("EBook", "1.2")
    gi.require_version("EBookContacts", "1.2")


def _books():
    _books_ready()
    from gi.repository import EBook, EDataServer
    reg = EDataServer.SourceRegistry.new_sync(None)
    out = []
    for src in reg.list_enabled(EDataServer.SOURCE_EXTENSION_ADDRESS_BOOK):
        try:
            out.append((src, EBook.BookClient.connect_sync(src, NO_WAIT, None)))   # 待たずに、手元に同期してある分を読む
        except Exception:
            continue
    return out


FACES = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "theta" / "faces"


def _vcard(text):
    """vCard の文字を [(名前, {引数}, 値)] に（折り返しをつなぎ、エスケープを戻す）"""
    lines, out = [], []
    for raw in text.replace("\r\n", "\n").split("\n"):
        if raw[:1] in (" ", "\t") and lines:
            lines[-1] += raw[1:]
        else:
            lines.append(raw)
    for ln in lines:
        if ":" not in ln:
            continue
        head, val = ln.split(":", 1)
        name, *params = head.split(";")
        prm = {}
        for p in params:
            k, _, v = p.partition("=")
            prm[k.upper()] = v
        name = name.split(".")[-1].upper()  # item1.EMAIL → EMAIL
        val = val.replace("\\n", "\n").replace("\\,", ",").replace("\\;", ";").replace("\\\\", "\\")
        out.append((name, prm, val))
    return out


def contacts():
    import base64
    import hashlib
    _books_ready()
    from gi.repository import EBookContacts as C
    people = []
    FACES.mkdir(parents=True, exist_ok=True)
    for src, client in _books():
        ok, found = client.get_contacts_sync("", None)
        for c in found or []:
            props = _vcard(c.to_string())
            get = lambda n: [v for k, _, v in props if k == n]
            name = (get("FN") or [""])[0].strip()
            emails, phones = get("EMAIL"), get("TEL")
            if not (name or emails or phones):
                continue
            cats = ",".join(get("CATEGORIES"))
            uid = (get("UID") or [name])[0]
            org = (get("ORG") or [""])[0].replace(";", " ").strip()
            face = ""
            for k, prm, v in props:
                if k != "PHOTO":
                    continue
                try:
                    if prm.get("ENCODING", "").lower() in ("b", "base64"):
                        data = base64.b64decode(v)
                        f = FACES / (hashlib.md5(uid.encode()).hexdigest() + ".img")
                        if not f.exists() or f.stat().st_size != len(data):
                            f.write_bytes(data)
                        face = "file://" + str(f)
                    elif v.startswith(("http", "file:")):
                        face = v
                except Exception:
                    pass
                break
            people.append({
                "uid": uid, "name": name or (emails + phones)[0],
                "emails": emails, "phones": phones,
                "org": org, "title": (get("TITLE") or [""])[0],
                "starred": "starred" in cats.lower() or "お気に入り" in cats,
                "face": face, "book": src.get_display_name(),
            })
    people.sort(key=lambda p: (not p["starred"], p["name"].lower()))
    out({"people": people})


def _target_book():
    """書き込み先：Google（GOA）の連絡先。無ければこの PC の連絡先"""
    books = _books()
    for src, client in books:
        if src.get_parent() and src.get_parent() != "local-stub" and not client.is_readonly():
            return client
    for src, client in books:
        if not client.is_readonly():
            return client
    raise RuntimeError("書き込める連絡先がありません")


def add_contact(data):
    _books_ready()
    from gi.repository import EBook
    from gi.repository import EBookContacts as C
    esc = lambda v: str(v).replace("\\", "\\\\").replace("\n", "\\n").replace(",", "\\,").replace(";", "\\;")
    name = (data.get("name") or "").strip()
    rows = ["BEGIN:VCARD", "VERSION:3.0", "FN:" + esc(name), "N:" + esc(name) + ";;;;"]
    rows += ["EMAIL;TYPE=INTERNET:" + esc(e) for e in (data.get("emails") or []) if e]
    rows += ["TEL;TYPE=CELL:" + esc(p) for p in (data.get("phones") or []) if p]
    if data.get("org"):
        rows.append("ORG:" + esc(data["org"]))
    if data.get("title"):
        rows.append("TITLE:" + esc(data["title"]))
    if data.get("note"):
        rows.append("NOTE:" + esc(data["note"]))
    rows.append("END:VCARD")
    c = C.Contact.new_from_vcard("\r\n".join(rows))
    ok, uid = _target_book().add_contact_sync(c, 0, None)   # 0 ＝ E_BOOK_OPERATION_FLAG_NONE
    out({"ok": bool(ok), "uid": uid})


def _gemini_key():
    k = os.environ.get("GEMINI_API_KEY")
    if k:
        return k
    try:
        return (Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "theta" / "gemini.key").read_text().strip()
    except OSError:
        return ""


def extract():
    """クリップボード → Gemini → 連絡先 1 件（確かめてから add-contact で保存）"""
    import base64
    import subprocess
    import urllib.request
    key = _gemini_key()
    if not key:
        raise RuntimeError("Gemini の API キーがありません（Super+T →「Gemini の API キーを入れる」）")
    types = subprocess.run(["wl-paste", "--list-types"], capture_output=True, text=True).stdout.split()
    ask = ("次の文章か画像（名刺・署名・メールなど）から、人の連絡先を 1 件読み取ってください。"
           "分からない項目は空にします。電話番号は見たとおりの形で。")
    parts = [{"text": ask}]
    img = next((t for t in types if t in ("image/png", "image/jpeg")), None)
    if img:
        data = subprocess.run(["wl-paste", "--type", img], capture_output=True).stdout
        parts.append({"inline_data": {"mime_type": img, "data": base64.b64encode(data).decode()}})
    else:
        text = subprocess.run(["wl-paste", "--no-newline", "--type", "text/plain"], capture_output=True, text=True).stdout
        if not text.strip():
            raise RuntimeError("クリップボードが空です（文章か名刺の画像をコピーしてから）")
        parts.append({"text": text[:8000]})
    strs = {"type": "ARRAY", "items": {"type": "STRING"}}
    body = json.dumps({"contents": [{"parts": parts}], "generationConfig": {
        "responseMimeType": "application/json", "responseSchema": {"type": "OBJECT", "properties": {
            "name": {"type": "STRING"}, "emails": strs, "phones": strs, "org": {"type": "STRING"},
            "title": {"type": "STRING"}, "note": {"type": "STRING"}}}}}).encode()
    last = None
    for m in ("gemini-2.5-flash", "gemini-2.5-flash-lite", "gemini-2.0-flash"):
        req = urllib.request.Request(f"https://generativelanguage.googleapis.com/v1beta/models/{m}:generateContent",
                                     data=body, headers={"Content-Type": "application/json", "x-goog-api-key": key}, method="POST")
        try:
            with urllib.request.urlopen(req, timeout=90) as r:
                d = json.load(r)
            out({"contact": json.loads(d["candidates"][0]["content"]["parts"][0]["text"])})
            return
        except Exception as e:
            last = e
    raise RuntimeError(f"Gemini: {last}")


def main(argv):
    cmd = argv[1] if len(argv) > 1 else "setup"
    try:
        if cmd == "setup":
            os.execvp(GOA_GTK, [GOA_GTK])
        elif cmd == "status":
            status()
        elif cmd == "events":
            now = int(time.time())
            start = int(argv[2]) if len(argv) > 2 else now - 86400
            end = int(argv[3]) if len(argv) > 3 else now + 14 * 86400
            events(start, end)
        elif cmd == "sync":
            sync()
        elif cmd == "mail":
            mail(int(argv[2]) if len(argv) > 2 else 20)
        elif cmd == "contacts":
            contacts()
        elif cmd == "extract":
            extract()
        elif cmd == "add-contact":
            add_contact(json.loads(argv[2] if len(argv) > 2 else sys.stdin.read()))
        else:
            sys.stderr.write(__doc__)
            return 2
    except Exception as e:
        out({"error": str(e)})
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
