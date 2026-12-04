"""theta-accounts — GNOME オンラインアカウント（GOA）でログインした Google などの予定とメールを、
シェル（Quickshell）が読める JSON で出す小さな道具。

  theta-accounts              アカウントの追加・削除の窓を開く
  theta-accounts status       つながっているアカウント
  theta-accounts events A B   A〜B（UNIX 秒）の予定（繰り返しは展開して 1 回ずつ）
  theta-accounts mail [N]     受信トレイの未読（各アカウント新しい順に N 件）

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

import gi

GOA_GTK = "@goagtk@"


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
    from gi.repository import ECal, EDataServer

    reg = EDataServer.SourceRegistry.new_sync(None)
    found, calendars = [], []
    for src in reg.list_enabled(EDataServer.SOURCE_EXTENSION_CALENDAR):
        ext = src.get_extension(EDataServer.SOURCE_EXTENSION_CALENDAR)
        name, color = src.get_display_name(), ext.get_color() or ""
        try:
            client = ECal.Client.connect_sync(src, ECal.ClientSourceType.EVENTS, 10, None)
        except Exception as e:  # つながらない暦は飛ばす（オフラインなど）
            calendars.append({"name": name, "error": str(e)})
            continue
        calendars.append({"name": name, "color": color})

        def take(icomp, istart, iend, *_):
            s, all_day = _time(istart)
            e, _ = _time(iend) if iend else (s, all_day)
            ev = {
                "title": icomp.get_summary() or "",
                "location": icomp.get_location() or "",
                "start": s, "end": max(e, s), "allDay": all_day,
                "calendar": name, "color": color,
            }
            if all_day:  # 終日は時刻にせず日付で渡す（時差に左右されない）
                ev["date"] = "%04d-%02d-%02d" % (istart.get_year(), istart.get_month(), istart.get_day())
                if iend:
                    ev["endDate"] = "%04d-%02d-%02d" % (iend.get_year(), iend.get_month(), iend.get_day())
            found.append(ev)
            return True

        client.generate_instances_sync(start, end, None, take)
    found.sort(key=lambda x: (x["start"], not x["allDay"], x["title"]))
    out({"calendars": calendars, "events": found})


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
        elif cmd == "mail":
            mail(int(argv[2]) if len(argv) > 2 else 20)
        else:
            sys.stderr.write(__doc__)
            return 2
    except Exception as e:
        out({"error": str(e)})
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
