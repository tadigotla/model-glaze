# Curiosity Journal — Specification

A local-first personal journal that captures the questions you ask, preserves them as a map of your own curiosity over time, and uses an on-device foundation model to redact personal information, extract themes, and make the archive searchable — all without anything leaving your machine.

---

## 1. Motivation

The questions a person asks reveal the shape of their mind more honestly than the answers they receive. In a world where most of our questions are now typed into LLMs and immediately forgotten by stateless inference endpoints, there is value in keeping a private, searchable record of one's own curiosity.

This tool captures that record. It treats each question as an artifact worth preserving, uses a local foundation model to process it safely, and never transmits raw entries anywhere.

## 2. Goals

- Capture questions (and optionally the context that prompted them) with minimal friction.
- Automatically redact personally identifiable information before the entry is stored on disk.
- Use a local foundation model for all sensitive processing, so no raw text leaves the device.
- Tag, categorize, and cluster entries over time to reveal patterns in the user's curiosity.
- Provide fast local search and simple export.
- Remain fully functional offline.

## 3. Non-Goals

- This is not a chatbot. It does not answer the captured questions.
- This is not a replacement for a general-purpose journaling app. It is focused on questions and curiosity.
- This is not a cloud service. There is no sync, no account, no telemetry.
- This does not attempt forensic-grade PII removal. It is a reasonable-effort redactor, not a compliance tool.

## 4. Core Concepts

### 4.1 Entry

The atomic unit of the journal. Each entry has:

- A unique ID (ULID or UUIDv7, time-sortable).
- A timestamp (captured automatically).
- The raw question text (kept only transiently; see §6).
- The redacted question text (what is persisted).
- An optional short context note ("why did I wonder this?").
- An optional source tag (e.g. `cli`, `reading`, `meeting`, `shower`).
- A set of auto-generated topic tags.
- A substitution map (see §6.3) stored alongside the redacted version.

### 4.2 Session

An optional grouping of entries captured close together in time or around a single train of thought. Sessions are inferred automatically (entries within N minutes of each other on related topics) but can be edited.

### 4.3 Theme

A higher-order cluster the model assigns across many entries over time. Themes are recomputed periodically as the archive grows. Examples: "how language models work", "career decisions", "cooking technique", "family health".

## 5. User Experience

### 5.1 Capture

Primary capture is a single CLI command:

```
journal "why do small language models hallucinate more than large ones?"
```

Optional flags:

```
journal "..." --context "was reading about 3B models" --source reading
journal                # opens $EDITOR for a longer entry
journal --voice        # dictation via macOS speech recognition (future)
```

The command should return in under a second for short entries. Model processing (redaction, tagging) happens synchronously but is fast on Apple Silicon; for long entries it may be deferred to a background step.

### 5.2 Review

```
journal list                    # recent entries, reverse chronological
journal list --today
journal list --week
journal list --tag "language models"
journal search "hallucination"  # full-text search over redacted entries
journal show <id>               # full entry with tags and context
journal themes                  # top themes across the archive
journal timeline                # month-by-month curiosity map
```

### 5.3 Export

```
journal export --format markdown > curiosity.md
journal export --format json > curiosity.json
journal export --since 2026-01-01
```

Exports always contain the redacted versions only.

## 6. Privacy & Redaction

### 6.1 Threat Model

The user is the only principal. The goal is to ensure that:

- Raw entries (before redaction) are never written to persistent storage.
- Stored entries do not contain PII that would be embarrassing, identifying, or sensitive if the archive were read by someone else (a family member, a future employer, a thief who stole the laptop).
- No data is transmitted off the device under any circumstances.

This is **not** a defense against a sophisticated attacker with disk-level access and the substitution maps; it is a defense against casual exposure.

### 6.2 Redaction Pipeline

Two passes, in order:

1. **Deterministic pass (regex).** Catches structured PII with high precision:
   - Email addresses
   - Phone numbers (international formats)
   - Credit card numbers (Luhn-validated)
   - Social Security / national ID numbers
   - IP addresses
   - URLs containing query parameters
   - Long hex strings (likely tokens, keys)

2. **Foundation model pass.** Catches fuzzy, contextual PII:
   - Personal names (first, last, nicknames)
   - Organization and employer names
   - Specific place names (home city, workplace, schools)
   - Relationship references ("my manager", "my daughter") — flagged but not necessarily replaced
   - Dates tied to identifying events (birthdays, anniversaries)

The model is prompted with guided generation to produce structured JSON:

```json
{
  "redacted_text": "...",
  "substitutions": [
    {"original": "Tarun", "replacement": "[PERSON_1]", "type": "name"},
    {"original": "Cisco", "replacement": "[ORG_1]", "type": "employer"}
  ],
  "confidence": "high" | "medium" | "low"
}
```

### 6.3 Substitution Map

For each entry, the mapping from original → replacement tokens is stored in a **separate encrypted file** (using macOS Keychain for the key). This allows the user to un-redact their own entries on demand, but means a plaintext read of the main journal file reveals nothing personal.

Stable replacements: the same original token gets the same replacement across all entries in the archive, so "Tarun" is always "[PERSON_1]" and themes still cluster correctly.

### 6.4 Raw Text Handling

Raw entry text lives only in process memory during capture. It is:

- Never written to the main database.
- Never written to logs.
- Passed to the foundation model via in-process API only (no disk intermediate).
- Zeroed from memory after redaction completes (best-effort).

### 6.5 User Override

The user can always view their own un-redacted entries via `journal show <id> --reveal`, which prompts for the macOS user password and uses the Keychain-stored key to reverse the substitution map for display only.

## 7. Model Usage

### 7.1 Primary Model

**Apple Foundation Model** via the `FoundationModels` Swift framework (macOS 26+). Chosen because:

- Fully on-device, zero network, zero cost per inference.
- Supports guided generation for reliable structured JSON output.
- Already integrated with macOS; no separate install needed on supported hardware.

### 7.2 Fallback Model

On machines without Apple Intelligence (older macOS, Intel Macs, restricted corporate devices), fall back to a local model served via **Ollama**:

- Default: `llama3.2:3b` (same size class as Apple's, 128K context).
- Alternative: `qwen3:4b` or `phi4-mini` for users who prefer them.

The fallback is configured in `~/.config/journal/config.toml`:

```toml
[model]
backend = "apple"          # or "ollama"
ollama_model = "llama3.2:3b"
ollama_endpoint = "http://localhost:11434"
```

### 7.3 Model Tasks

The model is called for three distinct tasks, each with its own prompt template:

1. **Redaction** — extract PII and return structured substitutions.
2. **Tagging** — assign 1–5 topic tags to a new entry, drawing from existing tags in the archive to encourage consistency.
3. **Theme clustering** — periodically (nightly, or on-demand via `journal themes --recompute`) re-cluster entries into higher-level themes.

Task 3 runs over batches; each batch is kept under the model's context window (4096 tokens for Apple's model). A map-reduce pattern summarizes batches and then summarizes the summaries.

### 7.4 Model Unavailability

If no local model is available (no Apple Intelligence, no Ollama running), the tool falls back to **regex-only redaction** and **no auto-tagging**. It warns the user once at startup but remains functional. No cloud model is ever called as a fallback.

## 8. Storage

### 8.1 Location

`~/.local/share/journal/` (follows XDG Base Directory spec on macOS/Linux).

### 8.2 Files

- `entries.db` — SQLite database with redacted entries, tags, timestamps, and full-text search index (FTS5).
- `substitutions.enc` — encrypted key-value store mapping entry IDs to their substitution maps. Encrypted with a key held in macOS Keychain under the service name `com.user.journal`.
- `config.toml` — user configuration.
- `themes.json` — cached theme clustering results.

### 8.3 Schema (SQLite)

```sql
CREATE TABLE entries (
  id TEXT PRIMARY KEY,
  created_at INTEGER NOT NULL,
  redacted_text TEXT NOT NULL,
  context TEXT,
  source TEXT,
  confidence TEXT,
  session_id TEXT
);

CREATE TABLE tags (
  entry_id TEXT NOT NULL,
  tag TEXT NOT NULL,
  PRIMARY KEY (entry_id, tag),
  FOREIGN KEY (entry_id) REFERENCES entries(id)
);

CREATE TABLE themes (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  description TEXT,
  last_computed INTEGER
);

CREATE TABLE entry_themes (
  entry_id TEXT NOT NULL,
  theme_id TEXT NOT NULL,
  PRIMARY KEY (entry_id, theme_id)
);

CREATE VIRTUAL TABLE entries_fts USING fts5(
  redacted_text, context, tags,
  content='entries', content_rowid='rowid'
);
```

## 9. Architecture

```
┌─────────────────────────────────────────────┐
│                   CLI                        │
│  (journal capture | list | search | show)    │
└──────────────────┬──────────────────────────┘
                   │
┌──────────────────▼──────────────────────────┐
│             Core Library                     │
│  ┌─────────┐  ┌──────────┐  ┌────────────┐  │
│  │ Capture │  │  Search  │  │   Export   │  │
│  └────┬────┘  └────┬─────┘  └─────┬──────┘  │
│       │            │               │         │
│  ┌────▼────────────▼───────────────▼──────┐ │
│  │        Redaction + Tagging             │ │
│  │  ┌──────────┐      ┌───────────────┐   │ │
│  │  │  Regex   │  ──▶ │ Model Client  │   │ │
│  │  │  Pass    │      └───────┬───────┘   │ │
│  │  └──────────┘              │           │ │
│  └──────────────────────────────┼─────────┘ │
└──────────────────────────────────┼───────────┘
                                   │
                   ┌───────────────┼───────────────┐
                   │               │               │
           ┌───────▼──────┐ ┌──────▼───────┐ ┌────▼─────┐
           │ Apple        │ │ Ollama       │ │ Regex    │
           │ Foundation   │ │ (fallback)   │ │ Only     │
           │ Models       │ │              │ │ (last    │
           │              │ │              │ │ resort)  │
           └──────────────┘ └──────────────┘ └──────────┘

           ┌─────────────────────────────────────────┐
           │              Storage                     │
           │  entries.db  │  substitutions.enc  │     │
           │  (SQLite)    │  (encrypted)        │ ... │
           └─────────────────────────────────────────┘
```

## 10. Technology Choices

- **Language:** Swift for the capture binary (required to call `FoundationModels` directly). A Python or Rust CLI wrapper is also acceptable if it shells out to a small Swift helper for model calls.
- **CLI framework:** Swift ArgumentParser, or Click/Typer if Python.
- **Storage:** SQLite with FTS5. Battle-tested, zero-config, fast.
- **Encryption:** macOS Keychain for key storage; `CryptoKit` (Swift) or `cryptography` (Python) for the actual symmetric encryption of the substitution map.
- **Packaging:** Homebrew tap for distribution. Single static binary if possible.

## 11. Milestones

**M1 — Minimum viable journal (1 week)**
- Capture command, SQLite storage, regex-only redaction, list + search. No model calls. Proves the workflow.

**M2 — Model-based redaction (1 week)**
- Integrate Apple Foundation Model for the redaction pass. Structured JSON output. Substitution maps stored (unencrypted for now).

**M3 — Tagging and themes (1 week)**
- Auto-tagging on capture. Nightly theme clustering. `journal themes` and `journal timeline`.

**M4 — Encryption and polish (1 week)**
- Keychain integration for substitution map encryption. `--reveal` flow. Export formats.

**M5 — Ollama fallback (optional)**
- Swap model backends via config. Test with `llama3.2:3b` and `qwen3:4b`.

## 12. Open Questions

- Should entries be immutable, or should the user be able to edit/delete them? (Philosophically, an honest record argues for immutability; practically, people make typos.)
- Should the tool support importing old questions from ChatGPT / Claude export files? This would bootstrap the archive but raises interesting redaction challenges on bulk data.
- Should there be an "insight" mode that surfaces forgotten entries from a year ago, the way a photos app does? Useful, but risks turning a private tool into a dopamine loop.
- How aggressive should theme clustering be? Too loose and everything lands in "misc"; too tight and the user sees 200 themes they can't navigate.
- Should voice capture (via macOS dictation) be a v1 feature or v2? It dramatically lowers capture friction but adds a speech-to-text dependency.

## 13. Success Criteria

The tool is successful if, after six months of use, the author can:

1. Run `journal timeline` and see a recognizable map of what they were curious about each month.
2. Run `journal themes` and discover at least one recurring theme they hadn't consciously noticed.
3. Open `entries.db` in a SQLite viewer and feel comfortable that nothing in it would embarrass them if a colleague glanced at the screen.
4. Grep six months of entries in under a second.
5. Write this exact sentence and have the tool correctly redact it: "I was talking to my manager Priya at Cisco yesterday and wondered…"

---

*A personal tool for a personal purpose. Build it small, keep it local, and let it quietly accumulate.*
