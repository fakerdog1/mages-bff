"""Local WoW chat collector. Only allowlisted public lines leave the reader."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import sqlite3
import subprocess
import time

ROOT = Path(__file__).resolve().parents[2]
BATCH = 250
LINE_LIMIT = 16384
STAMP = re.compile(r"^(\d{1,2}/\d{1,2}(?:/\d{2,4})?\s+\d\d?:\d\d:\d\d(?:\.\d+)?(?:\s*[+-]\d+(?::\d\d)?)?)\s+(.+)$")
# Forever writes a space between the character and realm in the native log.
NAME = r"[^\W\d_]+(?:[- ][\w'’\-]+)?"
SENDER = rf"(?P<who>\[{NAME}\]|{NAME})"
CHANNEL = re.compile(rf"^\[\d+\.\s*([^\]]+)\]\s+{SENDER}\s*:\s*(?P<text>.+)$")
NEAR = re.compile(rf"^{SENDER}\s+(?P<verb>says|yells|dit|crie)\s*:\s*(?P<text>.+)$", re.I)
COLORS = re.compile(r"\|c(?:[\da-fA-F]{8}|n[\w_]+:)|\|r")
LINK = re.compile(r"\|H([^|]*)\|h(.*?)\|h")
LABELS = {
    'trade': 'trade', 'commerce': 'trade', 'trade - city': 'trade', 'commerce - cité': 'trade',
    'trade (local)': 'trade', 'trade (services)': 'trade',
    'trade - services': 'trade', 'commerce - services': 'trade',
    'lookingforgroup': 'lfg', 'looking for group': 'lfg', 'recherchedegroupe': 'lfg',
    'recherche de groupe': 'lfg', 'worlddefense': 'other', 'défenseuniverselle': 'other',
    'guildrecruitment': 'other', 'guildrecruitment - city': 'other', 'recrutementdeguilde': 'other',
}
VERBS = {'says': 'say', 'dit': 'say', 'yells': 'yell', 'crie': 'yell'}


def public_line(raw, ignore):
    try:
        line = raw.decode('utf-8-sig').strip()
    except UnicodeDecodeError:
        return
    stamp = STAMP.fullmatch(line)
    if not stamp:
        return
    # Match the entire prefix before examining message content. A pasted
    # "[2. Trade]" in a whisper, party message or custom channel is private.
    body = COLORS.sub('', stamp[2])
    body = re.sub(r'^\|Hchannel:(?i:channel):[^|]*\|h(\[.*?\])\|h', r'\1', body)
    body = re.sub(r'^(\[\d+\.\s*[^\]]+\]\s+)?\|Hplayer:[^|]*\|h([^|]*)\|h', r'\1\2', body)
    match = CHANNEL.fullmatch(body)
    if match:
        name = match[1].casefold().strip()
        channel = LABELS.get(name)
        if name.split(' - ', 1)[0] in ('general', 'général', 'localdefense', 'défenselocale'):
            channel = 'general' if name.startswith('g') else 'other'
        if not channel:
            return
    else:
        match = NEAR.fullmatch(body)
        if not match:
            return
        channel = VERBS[match['verb'].casefold()]
    who = match['who'].strip('[]').casefold()
    if who in ignore or re.split('[- ]', who, maxsplit=1)[0] in ignore:
        return
    text = LINK.sub(lambda m: '[player]' if 'player' in m[1].lower().split(':')[0] else m[2], match['text'])
    text = re.sub(r'\|[TAK][^|]*\|[tak]', '', text)
    text = ' '.join(text.split())
    if not text or '|H' in text or '|K' in text:
        return
    return stamp[1], channel, text


def replay(texts):
    if not texts:
        return []
    proc = subprocess.run(['lua5.1', 'tools/audit/replay.lua'], cwd=ROOT, timeout=60,
                          input=''.join(t + '\n' for t in texts), encoding='utf8',
                          stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, check=True)
    lines = proc.stdout.splitlines()
    if len(lines) != len(texts):
        raise ValueError('Replay count mismatch')
    results = []
    for line in lines:
        result, *fields = line.split('\t')
        matches = [dict(service=fields[i], item=fields[i+1] or None) for i in range(0, len(fields), 2)]
        results.append((result, json.dumps(matches, ensure_ascii=False)))
    return results


def connect(path):
    db = sqlite3.connect(path)
    db.executescript("""
        CREATE TABLE IF NOT EXISTS cursor (
            id INTEGER PRIMARY KEY CHECK(id=1), offset INTEGER, fingerprint BLOB, processed INTEGER
        );
        CREATE TABLE IF NOT EXISTS messages (
            id INTEGER PRIMARY KEY, stamp TEXT, channel TEXT, text TEXT, result TEXT, matches TEXT
        );
    """)
    return db


def fingerprint(f, end):
    # Detect a new or rewritten log even if it already grew past our old cursor.
    f.seek(0)
    head = f.read(min(end, 128))
    f.seek(max(0, end - 256))
    return hashlib.sha256(head + f.read(min(end, 256))).digest()


def collect(db, path, ignore):
    with path.open('rb') as f, db:
        db.execute('BEGIN IMMEDIATE')
        offset, previous, processed = db.execute('SELECT offset, fingerprint, processed FROM cursor').fetchone() or (0, None, 0)
        if offset and fingerprint(f, offset) != previous:
            offset = 0
        f.seek(offset)
        rows = []
        complete = 0
        for _ in range(BATCH):
            raw = f.readline(LINE_LIMIT + 1)
            long_line = len(raw) > LINE_LIMIT
            while raw and long_line and not raw.endswith(b'\n'):
                raw = f.readline(LINE_LIMIT)
            if not raw.endswith(b'\n'):
                break  # retry a partial write on the next poll
            offset = f.tell()
            complete += 1
            if not long_line:
                row = public_line(raw, ignore)
                if row:
                    rows.append(row)
        if complete:
            digest = fingerprint(f, offset)
            scores = replay([r[2] for r in rows])
            db.executemany('INSERT INTO messages(stamp,channel,text,result,matches) VALUES (?,?,?,?,?)',
                           (r + score for r, score in zip(rows, scores, strict=True)))
            db.execute('INSERT OR REPLACE INTO cursor VALUES(1,?,?,?)', (offset, digest, processed + complete))
        return complete, len(rows)


def status(db):
    scanned = db.execute('SELECT processed FROM cursor').fetchone()
    count, hits = db.execute("SELECT COUNT(*),COUNT(CASE WHEN result != 'none' THEN 1 END) FROM messages").fetchone()
    print(f'{scanned[0] if scanned else 0} log lines checked, {count} public messages, {hits} potential requests.', flush=True)


def archive_status(db, path):
    counts = db.execute("SELECT channel, COUNT(*) FROM messages GROUP BY channel ORDER BY channel").fetchall()
    if counts:
        print("Saved by channel  " + "  ".join(f"{key} {count}" for key, count in counts))
    try:
        with path.open('rb') as f:
            size = f.seek(0, os.SEEK_END)
    except FileNotFoundError:
        print("Waiting for WoW to create its chat log.")
        return
    if not size:
        print("WoW's chat log is empty. Check /bff audit in game for live counts.")
    elif not counts:
        print("WoW has written data. No supported public lines archived yet.")
    else:
        print("Disk counts can lag behind /bff audit while WoW buffers chat.")


def export(db, path):
    temp = path.with_suffix('.tmp')
    with temp.open('w', encoding='utf8') as out:
        for i, stamp, channel, text, result, matches in db.execute('SELECT * FROM messages ORDER BY id'):
            row = dict(id=i, at=stamp, channel=channel, text=text, result=result, matches=json.loads(matches))
            out.write(json.dumps(row, ensure_ascii=False) + '\n')
    temp.replace(path)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=['watch', 'once', 'status', 'export'])
    parser.add_argument('log', type=Path)
    parser.add_argument('folder', type=Path)
    parser.add_argument('--ignore', action='append', default=[])
    args = parser.parse_args()
    os.umask(0o077)
    args.folder.mkdir(exist_ok=True, parents=True)
    db = connect(args.folder / 'public.sqlite3')
    ignore = {s.casefold() for s in args.ignore}
    if args.action == 'export':
        export(db, args.folder / 'public.jsonl')
    status(db)
    if args.action == 'status':
        archive_status(db, args.log)
    if args.action not in ('watch', 'once'):
        return
    print('Waiting for complete lines in WoWChatLog.txt. Only public messages are archived.', flush=True)
    while True:
        try:
            scanned, saved = collect(db, args.log, ignore)
            if saved:
                print(f'Archived {saved} public messages.', flush=True)
            if scanned == BATCH:
                continue
        except FileNotFoundError:
            if args.log.exists():
                raise
        except (OSError, sqlite3.Error, subprocess.SubprocessError) as exc:
            if args.action == 'once':
                raise
            print(f'Collector error ({type(exc).__name__}). Retrying in 5 seconds.', flush=True)
        if args.action == 'once':
            status(db)
            return
        time.sleep(5)


if __name__ == '__main__':
    main()
