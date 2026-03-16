#!/bin/bash
# knowledge.sh — Direct query to Mata's brain 👁️
# No HTTP, no server needed. Straight to SQLite via Python.

DB="/home/juxtapo/Server_files/nudger/mata/mata_linux.db"

usage() {
  cat <<'EOF'
knowledge.sh — Ask Mata directly 👁️

Usage:
  knowledge.sh <query>              Search file contents (FTS5)
  knowledge.sh -f <name>            Find by filename
  knowledge.sh -e .py <query>       Filter by extension
  knowledge.sh -e .py -f <name>     Filter by extension + filename
  knowledge.sh -s                   Index stats
  knowledge.sh -r [n]               Recent files (default 20)
  knowledge.sh -d <dir>             List indexed files in directory
  knowledge.sh --breadcrumb <name>  Find file + show header (hook-friendly)
  knowledge.sh --warp <name>        Find file + interactive pick + cd path
  knowledge.sh --reindex            Trigger re-index via API

Examples:
  knowledge.sh jaga_brain
  knowledge.sh -f "wolf"
  knowledge.sh -e .md constellation
  knowledge.sh -r 10
  knowledge.sh -d /root/Opus/Pool
  knowledge.sh --breadcrumb mercury.py
  knowledge.sh --warp gabriel.py
EOF
  exit 0
}

[ ! -f "$DB" ] && echo "❌ Mata DB not found: $DB" && exit 1
[ $# -eq 0 ] && usage

EXT=""
MODE="search"
LIMIT=20

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) usage ;;
    -f) MODE="find"; shift; QUERY="$1"; shift ;;
    -e) shift; EXT="$1"; shift ;;
    -s) MODE="stats"; shift ;;
    -r) MODE="recent"; shift; [ -n "$1" ] && [[ "$1" =~ ^[0-9]+$ ]] && LIMIT="$1" && shift ;;
    -d) MODE="dir"; shift; QUERY="$1"; shift ;;
    --breadcrumb) MODE="breadcrumb"; shift; QUERY="$1"; shift ;;
    --warp) MODE="warp"; shift; QUERY="$1"; shift ;;
    --reindex) curl -s -X POST "http://127.0.0.1:9874/reindex" && echo; exit 0 ;;
    *) QUERY="$1"; shift ;;
  esac
done

python3 - "$MODE" "$QUERY" "$EXT" "$LIMIT" "$DB" <<'PYEOF'
import sqlite3, sys, os
from datetime import datetime

mode, query, ext, limit, db = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4]), sys.argv[5]
conn = sqlite3.connect(db)

def fmt_size(b):
    if b < 1024: return f"{b}B"
    if b < 1024*1024: return f"{b/1024:.1f}K"
    return f"{b/(1024*1024):.1f}M"

def fmt_time(t):
    return datetime.fromtimestamp(t).strftime("%Y-%m-%d %H:%M")

def print_row(path, size, modified):
    rel = path.replace("/home/juxtapo/Opus/", "~/O/")
    print(f"  {fmt_size(size):>6}  {fmt_time(modified)}  {rel}")

if mode == "stats":
    total = conn.execute("SELECT COUNT(*) FROM files").fetchone()[0]
    exts = conn.execute("SELECT extension, COUNT(*) FROM files WHERE extension IS NOT NULL GROUP BY extension ORDER BY COUNT(*) DESC LIMIT 15").fetchall()
    last = conn.execute("SELECT MAX(indexed_at) FROM files").fetchone()[0]
    print(f"👁️ Mata Index: {total:,} files")
    if last: print(f"📅 Last crawl: {fmt_time(last)}")
    print(f"\n{'Ext':<8} {'Count':>6}")
    print(f"{'---':<8} {'---':>6}")
    for e, c in exts:
        print(f"{e:<8} {c:>6}")

elif mode == "find":
    sql = "SELECT path, size_bytes, modified_at FROM files WHERE filename LIKE ?"
    params = [f"%{query}%"]
    if ext:
        sql += " AND extension = ?"
        params.append(ext)
    sql += f" ORDER BY modified_at DESC LIMIT {limit}"
    rows = conn.execute(sql, params).fetchall()
    print(f"👁️ {len(rows)} file(s) matching '{query}'{'  [' + ext + ']' if ext else ''}\n")
    for path, size, mod in rows:
        print_row(path, size, mod)

elif mode == "search":
    sql = """SELECT f.path, f.size_bytes, f.modified_at,
             snippet(files_fts, 2, '>>>', '<<<', '...', 48) as snip
             FROM files_fts JOIN files f ON files_fts.rowid = f.id
             WHERE files_fts MATCH ?"""
    params = [query]
    if ext:
        sql += " AND f.extension = ?"
        params.append(ext)
    sql += f" ORDER BY rank LIMIT {limit}"
    rows = conn.execute(sql, params).fetchall()
    total = conn.execute("SELECT COUNT(*) FROM files_fts WHERE files_fts MATCH ?", (query,)).fetchone()[0]
    print(f"👁️ {total} match(es) for '{query}'{'  [' + ext + ']' if ext else ''}  (showing {len(rows)})\n")
    for path, size, mod, snip in rows:
        print_row(path, size, mod)
        if snip:
            print(f"         {snip.strip()[:120]}")

elif mode == "recent":
    sql = f"SELECT path, size_bytes, modified_at FROM files ORDER BY modified_at DESC LIMIT {limit}"
    rows = conn.execute(sql).fetchall()
    print(f"👁️ {len(rows)} most recent files\n")
    for path, size, mod in rows:
        print_row(path, size, mod)

elif mode == "dir":
    sql = "SELECT path, size_bytes, modified_at FROM files WHERE path LIKE ? ORDER BY path LIMIT 100"
    rows = conn.execute(sql, (f"{query}%",)).fetchall()
    print(f"👁️ {len(rows)} file(s) in {query}\n")
    for path, size, mod in rows:
        print_row(path, size, mod)

elif mode == "breadcrumb":
    sql = "SELECT path, size_bytes, modified_at FROM files WHERE filename LIKE ? ORDER BY modified_at DESC LIMIT 5"
    rows = conn.execute(sql, (f"%{query}%",)).fetchall()
    if not rows:
        print(f"📌 No files matching '{query}'")
    else:
        for path, size, mod in rows:
            print(f"📌 {path}")
            print(f"   [{fmt_size(size)} · {fmt_time(mod)}]")
            try:
                with open(path, 'r', errors='replace') as fh:
                    lines = []
                    for i, line in enumerate(fh):
                        if i >= 15: break
                        lines.append(line.rstrip())
                    if lines:
                        for l in lines:
                            print(f"   {l[:120]}")
            except:
                print(f"   ⚠️ Cannot read file")
            print()

elif mode == "warp":
    sql = "SELECT path, size_bytes, modified_at FROM files WHERE filename LIKE ? ORDER BY modified_at DESC LIMIT 10"
    rows = conn.execute(sql, (f"%{query}%",)).fetchall()
    if not rows:
        print(f"❌ No files matching '{query}'")
    elif len(rows) == 1:
        print(os.path.dirname(rows[0][0]))
    else:
        import sys as _sys
        print(f"📍 {len(rows)} matches for '{query}':", file=_sys.stderr)
        for i, (path, size, mod) in enumerate(rows):
            print(f"  [{i+1}] {path}", file=_sys.stderr)
        print(f"\nPick [1-{len(rows)}]: ", end="", file=_sys.stderr, flush=True)
        try:
            tty = open('/dev/tty', 'r')
            choice = int(tty.readline().strip())
            tty.close()
            if 1 <= choice <= len(rows):
                print(os.path.dirname(rows[choice-1][0]))
            else:
                print("❌ Invalid choice", file=_sys.stderr)
        except:
            print("❌ Cancelled", file=_sys.stderr)

conn.close()
PYEOF
