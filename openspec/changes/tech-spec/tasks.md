## 1. Repository Scaffolding

- [x] 1.1 Initialise `Package.swift` with Swift 6.0 language mode, `platforms: [.macOS("26.0")]` (macOS minimum; Linux builds are platform-unconditional in SPM), and the `journal` executable target
- [x] 1.2 Add `swift-argument-parser` dependency to `Package.swift`
- [x] 1.3 Add `GRDB.swift` dependency (pin minor version range) to `Package.swift`
- [x] 1.3a Add `swift-crypto` dependency to `Package.swift`; create `Sources/ModelClient/CryptoShim.swift` that re-exports `CryptoKit` on macOS and `Crypto` (swift-crypto) on Linux so all consumers use a single import
- [x] 1.4 Add `swift-snapshot-testing` dependency to `Package.swift`
- [x] 1.5 Create `Sources/CLI/`, `Sources/Core/`, `Sources/Redaction/`, `Sources/Storage/`, `Sources/ModelClient/` directories with placeholder `Module.swift` files
- [x] 1.6 Create `Tests/UnitTests/`, `Tests/IntegrationTests/` targets in `Package.swift`
- [x] 1.7 Add `Sources/Storage/Migrations/` directory and a `001_initial_schema.swift` migration file with the full schema (entries, tags, themes, entry_themes, entries_fts)

## 2. Dev Tooling

- [x] 2.1 Create `.mise.toml` pinning Swift 6.0 and Python 3.13
- [x] 2.2 Create `.swiftlint.yml` enabling `force_unwrapping`, `force_try`, `implicitly_unwrapped_optional`, and `line_length` rules
- [x] 2.3 Create `.swiftformat` with canonical formatting rules (indent size, trailing commas, etc.)
- [x] 2.4 Create `.pre-commit-config.yaml` with hooks for `swiftformat` (format-in-place) and `swiftlint` (lint-only)
- [x] 2.5 Create `Makefile` with `build`, `test`, `lint`, `clean`, and `dataset` targets
- [x] 2.6 Create `.github/workflows/ci.yml` with `test-macos` (macOS 26 runner) and `test-linux` (Ubuntu, Docker) jobs
- [x] 2.7 Add `pre-commit install` and `mise install` steps to `README.md` setup section

## 3. Containerisation (CI)

- [x] 3.1 Create `docker-compose.ci.yml` with an `ollama` service (`ollama/ollama:latest`, port 11434, health check on `GET /api/tags`)
- [x] 3.2 Add `db-fixture` service to `docker-compose.ci.yml` (`python:3.13-slim`) that pre-populates a temp `entries.db` with 100 synthetic entries
- [x] 3.3 Add an `ollama pull llama3.2:3b` step in the CI Linux job before integration tests run
- [x] 3.4 Add a note to `README.md` under "CI dependencies" explaining Docker is not required locally

## 4. ModelClient Protocol & Adapters

- [x] 4.1 Define `ModelClient` protocol in `Sources/ModelClient/ModelClient.swift` with `redact(text:)` and `tag(entry:existingTags:)` async methods
- [x] 4.2 Define `RedactionResult` struct (redacted_text, substitutions array, confidence)
- [x] 4.3 Implement `AppleModelClient` inside `#if canImport(FoundationModels)` compile guard using `FoundationModels` for redaction and tagging with guided JSON generation; the file SHALL NOT compile on Linux
- [x] 4.4 Implement `OllamaModelClient` making HTTP requests to `ollama_endpoint` with JSON body and parsing the response
- [x] 4.5 Implement `RegexOnlyClient` that runs only the deterministic regex pass and skips tagging
- [x] 4.6 Implement `ModelClientFactory` that reads `config.toml` and returns the appropriate concrete type; on Linux always defaults to `OllamaModelClient` regardless of `backend` config value; prints a one-time stderr warning if falling back to `RegexOnlyClient`
- [x] 4.7 Create `MockModelClient` in `Tests/UnitTests/` returning configurable canned responses

## 5. Regex Redaction Pass

- [x] 5.1 Implement regex patterns for: email, phone (international), credit card (Luhn), SSN-style IDs, IP addresses, URL query parameters, long hex strings
- [x] 5.2 Write table-driven unit tests in `Tests/UnitTests/RegexRedactionTests.swift` with at least one positive and one negative case per PII category
- [x] 5.3 Integrate the regex pass as the first stage in `Redaction/RedactionPipeline.swift`, run before the model pass

## 6. Storage Layer

- [x] 6.1 Implement GRDB migration runner in `Sources/Storage/DatabaseMigrator.swift`; ensure migrations run on first launch
- [x] 6.2 Implement `EntryRepository` with `insert`, `fetchAll`, `fetchByDateRange`, `fetchByTag`, and `search` (FTS5) methods
- [x] 6.3 Implement `TagRepository` with `insert` and `fetchAllTags` methods
- [x] 6.4 Define `KeyStore` protocol in `Sources/Storage/KeyStore.swift` with `store(key:)` and `retrieve() throws -> SymmetricKey` methods
- [x] 6.5 Implement `MacOSKeychainStore` (inside `#if os(macOS)`) storing the 256-bit key in macOS Keychain under service `com.user.journal`
- [x] 6.6 Implement `FileKeyStore` (all platforms; primary on Linux) storing the key at `~/.config/journal/.key` with `chmod 0600`; refuse to start and emit a clear error if file permissions are broader than `0600`
- [x] 6.7 Implement `SubstitutionStore` using AES-GCM-256 via `CryptoShim`; inject `KeyStore` as a dependency (no platform conditionals inside this class)
- [x] 6.8 Write unit tests for `SubstitutionStore` round-trip using an in-memory test key (bypasses both `MacOSKeychainStore` and `FileKeyStore`)

## 7. Core CLI Commands

- [x] 7.1 Implement `CaptureCommand` (`journal capture` / `journal "..."`) — calls redaction pipeline, saves redacted entry + substitution map, tags entry
- [x] 7.2 Implement `ListCommand` (`journal list`) with `--today`, `--week`, `--tag` flags
- [x] 7.3 Implement `SearchCommand` (`journal search <query>`) using FTS5 via `EntryRepository`
- [x] 7.4 Implement `ShowCommand` (`journal show <id>`) and `--reveal` flag (Keychain-authenticated un-redaction)
- [x] 7.5 Implement `ThemesCommand` (`journal themes` and `--recompute`) using the model's theme-clustering task (map-reduce over entry batches)
- [x] 7.6 Implement `TimelineCommand` (`journal timeline`) — month-by-month summary from `entries.db`
- [x] 7.7 Implement `ExportCommand` (`journal export`) with `--format markdown`, `--format json`, `--format jsonl`, and `--since` flags
- [x] 7.8 Wire all commands into `JournalCLI` root command in `Sources/CLI/main.swift`

## 8. JSONL Export & ML Data Pipeline

- [x] 8.1 Implement the `jsonl` export format in `ExportCommand` — one JSON object per line matching the defined schema (id, created_at, question, context, tags, theme, confidence, source)
- [x] 8.2 Verify no raw/unredacted text can appear in JSONL output (unit test asserting redacted form only)
- [x] 8.3 Create `scripts/prepare_dataset.py` with `--input` and `--output-dir` arguments implementing the filter → deduplicate → split pipeline
- [x] 8.4 Implement the SFT pair formatter in `prepare_dataset.py` (`{"prompt": "...", "completion": "tag1, tag2"}`); skip entries with no tags
- [x] 8.5 Create `tests/test_prepare_dataset.py` with pytest tests for filter, deduplicate, and split stages using synthetic JSONL fixtures
- [x] 8.6 Add `python-ci` job to `.github/workflows/ci.yml` running `pytest tests/`
- [x] 8.7 Add `make dataset` target that invokes `scripts/prepare_dataset.py` with a check for Python 3.13+
- [x] 8.8 Add "ML Data Pipeline" section to `README.md` with export and `make dataset` usage examples

## 9. Testing Infrastructure

- [x] 9.1 Configure code coverage collection in both `test-macos` and `test-linux` CI jobs; fail each job if `Sources/Core` or `Sources/Redaction` coverage falls below 80%
- [x] 9.2 Add `OLLAMA_TEST` environment variable skip guard to all `OllamaModelClient` integration tests (skip when not set)
- [x] 9.3 Write integration tests in `Tests/IntegrationTests/` for capture → list → search → export flow against a temp database
- [x] 9.4 Write snapshot tests for `journal list`, `journal show`, and `journal export --format markdown` output using `swift-snapshot-testing`; commit reference snapshots
- [x] 9.5 Write E2E tests for the full capture → search → JSONL export flow on **both** macOS and Linux runners; macOS additionally covers the `--reveal` (Keychain/`MacOSKeychainStore`) flow; Linux covers `FileKeyStore` and `OllamaModelClient` end-to-end
- [x] 9.6 Add `db-fixture` setup step in the CI Linux integration test job using the Docker fixture service
- [x] 9.7 Verify the `journal` binary compiles and all unit + integration tests pass on the Ubuntu Linux CI runner (no macOS-specific frameworks leaking in)

## 10. Packaging & Documentation

- [x] 10.1 Add Homebrew tap `Formula/journal.rb` skeleton (source URL, SHA placeholder, `swift build -c release` install block)
- [x] 10.2 Verify `make build` produces a single static binary in `.build/release/`
- [x] 10.3 Add `README.md` "Local development" section covering: `mise install`, `pre-commit install`, `make build`, `make test`
- [x] 10.4 Add `README.md` note explaining Docker is not required locally and is only used in CI
- [x] 10.5 Add `config/prompts/redact.txt`, `config/prompts/tag.txt`, `config/prompts/cluster.txt` prompt template files referenced by the model clients
