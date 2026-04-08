# Curiosity Journal

A local-first CLI tool that captures the questions you ask and preserves them as a private, searchable map of your curiosity over time — all processed on-device, nothing ever leaving your machine.

## What It Does

- **Capture** questions with a single command, plus optional context and source tags
- **Redact** PII before anything touches disk, using regex + a local foundation model
- **Tag and cluster** entries into topics and themes automatically
- **Search** the redacted archive fast with SQLite FTS5
- **Export** to Markdown or JSON on demand

## Tech Stack

| Layer | Choice | Why |
|---|---|---|
| Language | Swift (primary), Python wrapper acceptable | Required to call Apple `FoundationModels` directly |
| CLI framework | Swift ArgumentParser / Click / Typer | Ergonomic subcommand handling |
| Storage | SQLite + FTS5 | Zero-config, fast full-text search, battle-tested |
| Primary model | Apple Foundation Model (`FoundationModels`, macOS 26+) | Fully on-device, guided JSON generation, no cost |
| Fallback model | Ollama (`llama3.2:3b` by default) | Intel / older macOS support |
| Encryption | macOS Keychain (key) + CryptoKit (cipher) | Substitution map protection |
| Distribution | Homebrew tap, single static binary | Low-friction install |

## Project Structure (planned)

```
curiosity-journal/
├── Sources/
│   ├── CLI/              # ArgumentParser commands (capture, list, search, show, themes, export)
│   ├── Core/             # Capture, Search, Export modules
│   ├── Redaction/        # Regex pass + model client
│   └── Storage/          # SQLite schema, migrations, encrypted substitution store
├── Tests/
├── config/
│   └── prompts/          # Redaction, tagging, and clustering prompt templates
└── Package.swift
```

## Storage Layout

- **`~/.local/share/journal/entries.db`** — SQLite: redacted entries, tags, FTS5 index
- **`~/.local/share/journal/substitutions.enc`** — Encrypted per-entry PII substitution maps
- **`~/.local/share/journal/themes.json`** — Cached theme clustering results
- **`~/.config/journal/config.toml`** — User config (model backend, paths)

## Key Commands

```bash
# Capture
journal "why do small models hallucinate more?"
journal "..." --context "reading about 3B models" --source reading
journal            # opens $EDITOR

# Review
journal list
journal list --today | --week | --tag "language models"
journal search "hallucination"
journal show <id>
journal show <id> --reveal   # un-redacts via Keychain (prompts for password)

# Themes
journal themes
journal themes --recompute
journal timeline

# Export
journal export --format markdown
journal export --format json --since 2026-01-01
```

## Redaction Pipeline

Two sequential passes on every captured entry:

1. **Regex pass** — structured PII (emails, phone numbers, SSNs, IPs, credit cards, tokens)
2. **Model pass** — contextual PII (names, employers, places, relationship references)

The model returns structured JSON:

```json
{
  "redacted_text": "...",
  "substitutions": [
    { "original": "Priya", "replacement": "[PERSON_1]", "type": "name" },
    { "original": "Cisco", "replacement": "[ORG_1]",   "type": "employer" }
  ],
  "confidence": "high"
}
```

Substitution tokens are **stable across the archive**: the same original always maps to the same replacement, so themes still cluster correctly. The substitution map is stored separately, encrypted, and never written to `entries.db`.

Raw entry text lives only in process memory and is never written to disk.

## Model Tasks

| Task | Trigger | Notes |
|---|---|---|
| Redaction | Every capture | Regex first, then model |
| Tagging | Every capture | 1–5 tags; draws from existing tag vocabulary |
| Theme clustering | Nightly or `--recompute` | Map-reduce over entry batches, ≤4096 tokens per batch |

If no model is available, the tool falls back to regex-only redaction and skips auto-tagging. **No cloud model is ever used as a fallback.**

## Configuration

```toml
# ~/.config/journal/config.toml
[model]
backend = "apple"          # or "ollama"
ollama_model = "llama3.2:3b"
ollama_endpoint = "http://localhost:11434"
```

## Milestones

| # | Scope | Target |
|---|---|---|
| M1 | Capture + SQLite + regex redaction + list/search | Week 1 |
| M2 | Apple Foundation Model redaction, structured JSON, substitution maps | Week 2 |
| M3 | Auto-tagging, nightly theme clustering, `themes` + `timeline` commands | Week 3 |
| M4 | Keychain encryption, `--reveal` flow, export formats | Week 4 |
| M5 | Ollama fallback, multi-backend config *(optional)* | TBD |

## Design Principles

- **Local-first, offline-capable.** No network calls ever, even as a fallback.
- **Privacy by default.** PII is redacted before storage; raw text never touches disk.
- **Minimal friction.** Capture must return in under a second for short entries.
- **Not a chatbot.** The tool records questions; it does not answer them.
- **Not a compliance tool.** Reasonable-effort redaction, not forensic-grade.

## Open Questions

- Should entries be immutable, or allow edit/delete? (Immutability is philosophically honest; typos are practically annoying.)
- Import from ChatGPT / Claude export files to bootstrap the archive?
- "On this day" insight mode, surfacing entries from a year ago?
- How granular should theme clustering be? Too tight → 200 micro-themes; too loose → everything is "misc".
- Voice capture via macOS dictation: v1 or v2?
