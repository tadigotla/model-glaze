## Context

The product spec for Curiosity Journal is written but does not commit to specific technologies, testing practices, containerization strategy, or an ML data-export path. All five areas are cross-cutting: they influence the package manifest, CI pipeline, folder layout, and every subsequent implementation milestone. Locking them down in a design document before any code is written removes ambiguity from the `tasks` phase and prevents costly rework.

The tool targets macOS and Linux as first-class platforms. On macOS 26+, `AppleModelClient` calls the native `FoundationModels` framework directly. On Linux — or on any Mac where Apple Intelligence is off or unavailable — `OllamaModelClient` is the primary inference backend (supporting `llama3.2:3b`, `gemma3:4b`, `phi4-mini`, and any model the user has pulled). `FoundationModels` and the macOS Keychain cannot be containerized and are gated by `#if canImport(FoundationModels)` / `#if os(macOS)` compile-time guards; everything else in the stack is cross-platform.

## Goals / Non-Goals

**Goals:**
- Pick a primary language and justify it relative to alternatives.
- Define dev-tooling (linter, formatter, toolchain manager, CI) with concrete config filenames.
- Establish a clear Docker boundary: what runs in containers, what never can.
- Define a three-layer test pyramid with coverage targets and test infrastructure choices.
- Design a JSONL export + dataset preparation pipeline that can feed a local LoRA fine-tune.
- Support macOS 26+ and Linux (Ubuntu 22.04+) as first-class targets with a single codebase.

**Non-Goals:**
- Choosing a specific ML training framework (PyTorch, MLX, etc.) — that is user-controlled downstream.
- Implementing any of the above — this document feeds `tasks.md`.
- Supporting Windows.

## Decisions

### 1. Primary Language: Swift 6

**Decision:** Swift 6 (strict concurrency on by default). macOS 26+ and Linux (Ubuntu 22.04+) are both first-class targets.

**Why Swift over Python:**
- `FoundationModels` and `CryptoKit` are Swift/ObjC-only frameworks. A Python binary would need to shell out to a Swift helper for every model call and every Keychain operation — two process hops per entry capture. That is slow on the hot path.
- Swift 6 strict concurrency gives compile-time guarantees that raw entry data does not escape to unsafe contexts (critical for the zero-persistent-raw-text invariant).
- Swift compiles to a single static binary with no interpreter dependency on the user's machine.

**Why not Rust:**
- No first-party bindings to `FoundationModels` or Keychain exist. The Swift-shelling-out problem is identical to Python, with the added cost of maintaining unsafe FFI bindings.

**Python is retained** as the runtime for `scripts/prepare_dataset.py` (ML export helper only). It is never part of the main binary.

**Package manager:** Swift Package Manager (SPM). No CocoaPods or Carthage — SPM is sufficient and avoids extra tooling.

---

### 2. CLI Framework: Swift ArgumentParser

**Decision:** [`swift-argument-parser`](https://github.com/apple/swift-argument-parser) (Apple-maintained, first-party feel).

**Rationale:** Mature, well-typed subcommand model. Generates help text automatically. No alternative comes close for Swift CLI work; no evaluation needed.

---

### 3. Storage: SQLite via GRDB

**Decision:** [`GRDB.swift`](https://github.com/groue/GRDB.swift) as the SQLite wrapper. FTS5 used for full-text search. Schema as defined in the product spec.

**Why GRDB over raw `SQLite3`:** Type-safe query builder, migration support out of the box, async observation API. Reduces boilerplate significantly.

**Why not Core Data / SwiftData:** Overkill for a flat, append-mostly table; FTS5 integration requires raw SQL anyway.

---

### 4. Encryption: swift-crypto + Platform-Adaptive Key Storage

**Decision:** AES-GCM-256 everywhere. On macOS the cipher comes from `CryptoKit` (zero extra dependency); on Linux it comes from Apple's open-source [`swift-crypto`](https://github.com/apple/swift-crypto), which exposes an identical API under `import Crypto`. A single `CryptoShim.swift` file re-exports the right module so all other source files have no `#if` noise.

Key storage is abstracted behind a `KeyStore` protocol with two concrete implementations:

| Platform | Implementation | Storage |
|---|---|---|
| macOS | `MacOSKeychainStore` | macOS Keychain, service `com.user.journal` |
| Linux | `FileKeyStore` | `~/.config/journal/.key`, permissions `0600`, owner-readable only |

`FileKeyStore` generates a 256-bit random key on first use, writes it with `chmod 0600`, and refuses to start if the file is readable by group or world. Not hardware-backed, but the strongest portable option that works on headless Linux servers without a D-Bus session.

**Alternative considered — XDG Secret Service (libsecret):** Works on GNOME/KDE desktops; not available on headless servers or minimal containers. Rejected as the default; can be added later as an opt-in `--use-secret-service` flag.

**Alternative considered — SQLCipher:** Encrypts the whole database but adds a native binary dependency and complicates FTS5. AES-GCM on the substitution file remains the right blast-radius choice regardless of platform.

---

### 5. Model Layer: Protocol-Oriented Adapter

**Decision:** Define a `ModelClient` protocol with three concrete implementations:
- `AppleModelClient` — calls `FoundationModels`, macOS-only, excluded from the Linux build via `#if canImport(FoundationModels)`.
- `OllamaModelClient` — calls the Ollama HTTP API at the configured endpoint, cross-platform. This is the primary backend on Linux. Supports any model the user has pulled (`llama3.2:3b`, `gemma3:4b`, `phi4-mini`, etc. — model name is a config value).
- `RegexOnlyClient` — no model, cross-platform last-resort fallback.

A `ModelClientFactory` reads `config.toml` at startup. On Linux it defaults to `OllamaModelClient` regardless of the `backend` config value and never attempts to instantiate `AppleModelClient`.

**Why a protocol:** Makes every backend and the no-model path first-class and testable without mocking a framework. Unit tests inject a `MockModelClient` that returns canned JSON.

---

### 6. Dev Tooling

| Tool | Choice | Rationale |
|---|---|---|
| Toolchain manager | `mise` | Single `.mise.toml` pins Swift and Python versions. Reproducible across machines without Homebrew version drift. |
| Linter | `swiftlint` | Industry standard; has rules for memory safety and force-unwrap that matter here. |
| Formatter | `swiftformat` | Deterministic; integrates with pre-commit. Separate from SwiftLint (different concerns). |
| Pre-commit hooks | `pre-commit` framework | Runs swiftformat + swiftlint on changed files only; fast in practice. |
| Build / task runner | `Makefile` | `make build`, `make test`, `make lint`, `make dataset`. Dead-simple; no additional runtime needed. |
| CI | GitHub Actions | macOS 26 runner for Apple model path; Ubuntu runner for Ollama fallback path. |

---

### 7. Containerization

**Hard boundary:** The production binary cannot run in a container. macOS Keychain and `FoundationModels` are host-only.

**Docker is used only in CI for two purposes:**

1. **Ollama service** (`docker-compose.ci.yml`): Ubuntu CI job spins up `ollama/ollama:latest`, pulls `llama3.2:3b`, runs integration tests against the `OllamaModelClient`. This is the only reliable way to test the fallback path in CI without a macOS-with-Apple-Intelligence runner.

2. **SQLite fixture service (optional):** A `python:3.13-slim` container pre-populates a test `entries.db` with 100 synthetic entries for integration and E2E tests. Removes the setup burden from test code.

`Dockerfile` for the main binary is **not** created. A note in `README.md` will explain why.

---

### 8. Testing Strategy

**Three-layer pyramid:**

```
                ┌──────────┐
                │   E2E    │  ~5 scenarios, macOS runner only
                ├──────────┤
                │  Integ.  │  ~30 tests, real SQLite + Ollama container
                ├──────────┤
                │   Unit   │  ~150+ tests, no I/O, fast
                └──────────┘
```

**Unit tests (XCTest + Swift Testing):**
- Regex pass: table-driven tests over known PII patterns.
- Model JSON parsing: every output shape the model can return, including malformed JSON.
- Substitution map: round-trip encode/decrypt.
- Tag normalization, theme clustering logic (pure functions, no model call).
- `MockModelClient` injectable via the `ModelClient` protocol.

**Integration tests:**
- CLI commands against a temporary `entries.db` (created and torn down per test).
- `OllamaModelClient` against the Docker Ollama service (CI only, skipped locally unless `OLLAMA_TEST=1`).
- Keychain operations against the macOS simulation keychain (set `SecItemAdd` to use `kSecAttrAccessGroupToken` test domain).

**E2E tests:**
- Full `journal capture → journal search → journal export` flow.
- Run on **both** macOS and Linux GitHub Actions runners.
- macOS runner additionally covers `AppleModelClient` and the `--reveal` (Keychain) flow.
- Linux runner covers `OllamaModelClient` (Docker) and `FileKeyStore` end-to-end.
- Assert on CLI exit codes and output snapshots (using `swift-snapshot-testing`).

**Coverage target:** ≥ 80 % on `Sources/Core` and `Sources/Redaction`. No coverage gate on CLI (output format is snapshot-tested instead).

**Framework choice:** `swift-testing` (new, macOS 26 native) for unit/integration. `XCTest` retained for E2E where `swift-testing` async support is immature. `swift-snapshot-testing` for CLI output.

---

### 9. ML Data Pipeline

**Export format:** `journal export --format jsonl` emits one JSON object per line:

```jsonc
{
  "id": "01HZ...",
  "created_at": "2026-04-08T09:00:00Z",
  "question": "<redacted text>",
  "context": "<optional redacted context>",
  "tags": ["language models", "hallucination"],
  "theme": "how LLMs work",
  "confidence": "high",
  "source": "reading"
}
```

**`scripts/prepare_dataset.py`** (Python 3.13, stdlib + `datasets` optional):
1. Load the JSONL export.
2. Filter to `confidence: high` only (removes low-quality redactions).
3. Near-deduplicate using SHA-256 of normalized question text (lowercased, whitespace-collapsed). Keep one representative per cluster.
4. Format as SFT pairs: `{"prompt": "<question>", "completion": "<tags joined by comma>"}`.
5. Stratified 90/10 train/val split.
6. Output `train.jsonl` + `val.jsonl` ready for `ollama create` or any HuggingFace `trl` SFT script.

**Why SFT over RLHF/DPO:** The only available signal is the user's own tagging corrections (if any). SFT on the tag prediction task is the simplest meaningful use of the data. RLHF would require preference pairs the tool doesn't collect.

**No ML framework is bundled.** The script produces standard JSONL. The user runs their own training setup (MLX LoRA, `trl`, Unsloth, etc.) against it.

## Risks / Trade-offs

- **`FoundationModels` API stability** → macOS 26 is a beta. If the API changes before release, `AppleModelClient` needs to be updated. Mitigation: the `ModelClient` protocol means the rest of the codebase is insulated; only one file changes.
- **Linux file-based key storage is not hardware-backed** → A root user or attacker with read access to `~/.config/journal/` can steal the key. Mitigation: `FileKeyStore` enforces `0600` permissions at startup and emits a hard error if they have been changed. Users needing stronger guarantees can run on macOS or add Secret Service support later.
- **GitHub Actions macOS 26 runner availability** → Apple Intelligence runners may not be available in public repos at GA. Mitigation: smoke-test the Apple path in a local developer workflow; CI tests the Ollama path on Linux. Add a `# requires-self-hosted` label on the macOS E2E job.
- **SwiftLint / SwiftFormat toolchain coupling** → version drift between developer machines. Mitigation: `mise` pins both; pre-commit enforces the pinned version.
- **Python script as an afterthought** → `scripts/prepare_dataset.py` is not tested by the Swift test suite. Mitigation: add a `pytest` suite with synthetic JSONL fixtures; run it in a dedicated `python-ci` job.
- **GRDB major version churn** → GRDB is a third-party dependency with occasional breaking migrations. Mitigation: pin a minor version range in `Package.swift`; migrations are isolated in `Sources/Storage/Migrations/`.

## Open Questions

- Should `swift-snapshot-testing` be replaced by the built-in `#snapshot` macro in Swift 6.1 if it ships before M1? (Low risk to defer.)
- How should the `prepare_dataset.py` script handle multi-lingual entries? (Out of scope for the initial pass; tag tagger is English-biased anyway.)
- Should the JSONL export be gated behind `--reveal` (un-redacted) or always export the redacted version only? Decision: always redacted-only by default; add `--reveal` as a future flag if needed.
