# crumbtrail 🍞

**Local-first file intelligence for AI-assisted development.**
No cloud. No vectors. No embeddings. Just SQLite + shell.

---

## What is this?

Your files are scattered across drives, projects, and dimensions. Your AI assistant doesn't know where anything is. The industry solution? Upload everything to a cloud vector database and pray.

**crumbtrail** takes a different approach:

1. **Index** your filesystem into a local SQLite FTS5 database
2. **Search** with a single CLI command — filenames, content, or both
3. **Breadcrumb** — grab a file's identity (path + header) in one shot
4. **Warp** — jump to any file's directory instantly
5. **Hook** — auto-inject file context into AI prompts when you reference them

Zero network calls. Zero API keys. Works offline. Works on a potato.

---

## How it works

```
┌─────────────┐     ┌──────────────┐     ┌─────────────┐
│  mata.py    │────▶│  SQLite DB   │◀────│  knowledge  │
│  (indexer)  │     │  (FTS5)      │     │  (CLI)      │
└─────────────┘     └──────┬───────┘     └──────┬──────┘
                           │                     │
                    70k+ files indexed    search / breadcrumb / warp
                           │                     │
                           └─────────┬───────────┘
                                     │
                              ┌──────▼──────┐
                              │  AI Hook    │
                              │  (optional) │
                              └─────────────┘
                              auto-inject file
                              context into prompts
```

---

## Components

### `mata.py` — The Indexer 👁️

Crawls your filesystem, indexes file metadata + content previews into SQLite with FTS5 full-text search.

- Multi-threaded crawling (configurable thread count)
- Content preview extraction for text files
- Skips binary files, node_modules, .git, etc.
- Built-in FastAPI server for HTTP queries (optional)
- Indexes 70k+ files in under a minute

```bash
# Index your system
python3 mata.py --config config.json

# Run with API server
python3 mata.py --config config.json --serve
```

### `knowledge` — The CLI 🔍

Single command interface to query the index. No server needed — talks directly to SQLite.

```bash
# Find files by name
knowledge -f mercury.py

# Full-text content search
knowledge "market flow radar"

# Filter by extension
knowledge -e .py "fetch signals"

# Breadcrumb — file identity for AI context
knowledge --breadcrumb mercury.py

# Warp — interactive jump to file location
knowledge --warp gabriel.py

# Recent files
knowledge -r 10

# List files in a directory
knowledge -d /home/user/projects/

# Index stats
knowledge -s
```

### `wtdf` — Where The Damn File 😂

Shell function that wraps `knowledge --warp` for quick directory jumping:

```bash
# Add to .bashrc / .zshrc
wtdf() { cd "$(knowledge --warp "$1")"; }

# Usage
wtdf gabriel.py
# → shows picker if multiple matches → cd into the directory
```

---

## Breadcrumb — The "Local RAG"

The killer feature. When you reference a file in conversation with an AI assistant, the breadcrumb hook automatically injects that file's identity into the prompt.

### How it works

You type:
```
we already got *mercury.py* for this kind of thing
```

The hook captures `*mercury.py*`, runs `knowledge --breadcrumb mercury.py`, and injects:

```
📌 /home/user/projects/mercury/mercury.py
   [17.2K · 2026-03-15 23:11]
   #!/usr/bin/env python3
   """
   ☿ Mercury v0.1 — The Market Flow Radar (Phase 1 MVP)
   "The messenger reads the river before anyone hears the flood."

   Fetches flow signals from:
   - CoinGecko (Trending)
   - BNM (MYR Rates)
   - Fear & Greed Index
   - Reddit RSS (Crypto / Finance)
   """
```

Your AI now knows what `mercury.py` is without you explaining. No vector search. No embeddings. Just the file's own header — the identity it already carries.

### Multiple matches

If `*gabriel.py*` exists in 3 locations, all breadcrumbs are injected. The AI figures out which one you mean from conversation context.

```
📌 /home/user/projects/gabriel/gabriel.py
   [49.6K · 2026-03-08]
   👼 Gabriel v0.3 — The Opportunity Radar

📌 /home/user/backup/gabriel.py
   [12.1K · 2025-11-20]
   # Gabriel v0.1 — original prototype
```

---

## Configuration

```json
{
    "index_roots": ["/home/user", "/projects"],
    "db_path": "./crumbtrail.db",
    "crawler_threads": 4,
    "batch_size": 1000,
    "content_preview_chars": 2000,
    "max_file_size_mb": 50,
    "skip_dirs": ["node_modules", ".git", "__pycache__", ".venv", "dist", "build"],
    "skip_extensions": [".exe", ".dll", ".so", ".bin", ".db", ".pyc"],
    "text_extensions": [".py", ".js", ".ts", ".rs", ".go", ".md", ".txt", ".json", ".yaml", ".sh"]
}
```

---

## Installation

```bash
# 1. Clone
git clone https://github.com/yourusername/crumbtrail.git
cd crumbtrail

# 2. Install dependencies
pip install fastapi uvicorn  # only needed if using API server mode

# 3. Configure
cp config.example.json config.json
# Edit index_roots and db_path

# 4. Index
python3 mata.py --config config.json

# 5. Set up CLI
ln -s $(pwd)/knowledge.sh /usr/local/bin/knowledge
# Edit DB path in knowledge.sh to match your config

# 6. (Optional) Add warp alias to shell
echo 'wtdf() { cd "$(knowledge --warp "$1")"; }' >> ~/.bashrc
```

---

## Philosophy

> "Instead of making AI smarter about your files, make your files findable by AI."

Traditional RAG: embed documents → vector DB → semantic search → inject top-K → hope for the best.

crumbtrail: index files → keyword search → grab the file's own header → inject exactly what's referenced.

The difference:
- **RAG guesses** what's relevant based on vector similarity
- **crumbtrail lets you point** at what's relevant with `*filename*` syntax

Human intuition picks the file. The tool fills in the details. No guessing.

---

## Stack

| Layer | Tool | Why |
|-------|------|-----|
| Index | SQLite + FTS5 | Built into Python. No external DB. Portable. Fast. |
| Crawl | Python threading | Good enough for local filesystems |
| CLI | Bash + Python inline | Zero compile step. Works everywhere. |
| Hook | JavaScript (Claude Code) | Matches CC hook system. Adaptable to other AI tools. |

---

## Performance

| Metric | Value |
|--------|-------|
| Index 70k files | ~45 seconds |
| FTS5 search | <50ms |
| Breadcrumb lookup | <100ms |
| DB size (70k files) | ~100MB |
| RAM usage (CLI) | Negligible |
| Dependencies | Python 3.8+, SQLite (built-in) |

---

## License

MIT — do whatever you want with it.

---

*Built through FAFO experimentation. No frameworks were harmed in the making of this tool.*
