## Why

The product spec leaves technology choices open (Swift vs. Python, testing untouched, no Docker decision, no ML export path). Before any code is written we need firm, justified decisions on the full stack — including dev tooling, containerization strategy, testing approach, and how the collected data can be fed back into a future ML model — so every milestone has a clear foundation to build on.

## What Changes

- Select the primary implementation language and package manager.
- Select development-time tooling (linter, formatter, pre-commit hooks, CI).
- Decide where Docker fits (and where it does not) for this macOS-native tool.
- Define the testing strategy (unit / integration / end-to-end) and coverage targets.
- Design a data-export pipeline so accumulated redacted entries can be used to fine-tune or evaluate a small model offline.

## Capabilities

### New Capabilities

- `tech-stack`: Core language (Swift), package manager (SPM), CLI framework (ArgumentParser), storage (SQLite/FTS5), encryption (CryptoKit + Keychain), model adapters (Apple FoundationModels + Ollama HTTP). Includes rationale for Swift-primary with an optional thin Python shim for scripting tasks.
- `dev-tooling`: Development environment setup — Swift toolchain version pin, `swiftformat` + `swiftlint` config, pre-commit hooks, GitHub Actions CI matrix (macOS 26 runner for Apple model smoke tests; Linux runner for Ollama fallback tests). Also covers `mise`/`asdf` for toolchain management and a `Makefile` with canonical `make build`, `make test`, `make lint` targets.
- `containerization`: Docker is **not** used for the production binary (macOS Keychain and FoundationModels are host-only). Docker **is** used for: (1) running Ollama in CI on Linux to test the fallback path, and (2) an isolated SQLite integration-test fixture. Specifies the minimal `docker-compose.ci.yml` for those two services.
- `testing-strategy`: Three-layer pyramid — unit (pure logic, model JSON parsing, regex redaction, substitution-map round-trips), integration (CLI commands against a temp SQLite fixture, Ollama container), and E2E (full capture-to-search flow on a macOS runner). Coverage target ≥ 80 % of Core and Redaction modules. Snapshot tests for CLI output format stability.
- `ml-data-pipeline`: `journal export --format jsonl` produces a JSONL file of redacted entries with tags and themes, structured for supervised fine-tuning (input = question, output = tags + theme). Includes a `scripts/prepare_dataset.py` helper that filters by confidence, deduplicates near-duplicate questions via hashing, and splits into train/val sets. Designed so a user can periodically export and run a LoRA fine-tune of a small base model (e.g., `llama3.2:3b`) locally via Ollama.

### Modified Capabilities

<!-- No existing specs yet — this change introduces all new ones. -->

## Impact

- **Package manifest**: `Package.swift` gains explicit Swift 6.0 minimum, dependencies for `swift-argument-parser`, and test target configuration.
- **CI**: `.github/workflows/ci.yml` added. macOS-only jobs for FoundationModels; Linux jobs use `docker-compose.ci.yml` for Ollama.
- **New files**: `Makefile`, `.swiftlint.yml`, `.swiftformat`, `.pre-commit-config.yaml`, `docker-compose.ci.yml`, `scripts/prepare_dataset.py`.
- **No breaking changes to the journal data format** — the JSONL export is additive; existing `entries.db` schema is unchanged.
- **Dependency on Python scripting runtime** introduced only for `scripts/prepare_dataset.py` (optional, not part of the main binary).
