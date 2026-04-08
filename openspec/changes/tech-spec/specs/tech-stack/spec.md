## ADDED Requirements

### Requirement: Swift 6 is the primary implementation language
The project SHALL be implemented in Swift 6 with strict concurrency enabled (`swift-6` language mode in `Package.swift`). The minimum macOS deployment target SHALL be macOS 26.0.

#### Scenario: Package manifest declares Swift 6 language mode
- **WHEN** `Package.swift` is inspected
- **THEN** it SHALL contain `.swiftLanguageVersion: [.v6]`; the `platforms` field SHALL declare `.macOS("26.0")` but SHALL NOT restrict Linux builds (SPM Linux targets are platform-unconditional)

#### Scenario: Strict concurrency prevents raw text escape
- **WHEN** a function attempts to store raw (unredacted) entry text in a `Sendable` type or cross an actor boundary
- **THEN** the Swift compiler SHALL emit a concurrency error at compile time

---

### Requirement: Python is restricted to the dataset preparation script
Python (3.13+) SHALL only be used for `scripts/prepare_dataset.py`. It SHALL NOT be part of the main binary, SHALL NOT be called at journal capture time, and SHALL NOT be a runtime dependency for end users.

#### Scenario: Main binary has no Python dependency
- **WHEN** the compiled `journal` binary is run on a clean macOS machine with no Python installed
- **THEN** it SHALL launch and capture entries successfully

#### Scenario: Dataset script fails gracefully without Python
- **WHEN** a user runs `make dataset` and Python 3.13+ is not available
- **THEN** the Makefile target SHALL print a clear error message and exit non-zero without silently producing empty output

---

### Requirement: Swift Package Manager is the sole Swift package manager
The project SHALL use SPM exclusively. CocoaPods and Carthage SHALL NOT be used. All Swift dependencies SHALL be declared as `.package(url:, from:)` entries in `Package.swift`.

#### Scenario: No Podfile or Cartfile present
- **WHEN** the repository root is inspected
- **THEN** no `Podfile`, `Podfile.lock`, `Cartfile`, or `Cartfile.resolved` SHALL exist

---

### Requirement: CLI is built with swift-argument-parser
The command-line interface SHALL use [`swift-argument-parser`](https://github.com/apple/swift-argument-parser) for all subcommands, flags, and arguments.

#### Scenario: All subcommands appear in --help output
- **WHEN** the user runs `journal --help`
- **THEN** the output SHALL list `capture`, `list`, `search`, `show`, `themes`, `timeline`, and `export` as subcommands

#### Scenario: Unknown subcommand produces a usage error
- **WHEN** the user runs `journal frobnicate`
- **THEN** the binary SHALL exit with a non-zero status and print a usage hint referencing `--help`

---

### Requirement: Storage uses GRDB.swift over SQLite with FTS5
The journal database SHALL use [GRDB.swift](https://github.com/groue/GRDB.swift) as the SQLite wrapper. Full-text search SHALL use the FTS5 extension. The schema SHALL match the structure defined in the product specification (entries, tags, themes, entry_themes, entries_fts).

#### Scenario: FTS5 search returns relevant entries
- **WHEN** an entry containing the word "hallucination" has been captured
- **AND** the user runs `journal search "hallucination"`
- **THEN** that entry SHALL appear in the results

#### Scenario: GRDB migrations run on first launch
- **WHEN** the journal binary is run for the first time and no database exists
- **THEN** `entries.db` SHALL be created with all required tables and indexes applied

---

### Requirement: Encryption uses AES-GCM-256 via CryptoKit (macOS) or swift-crypto (Linux)
The substitution map SHALL be encrypted using AES-GCM-256. On macOS the implementation SHALL use `CryptoKit.AES.GCM`. On Linux it SHALL use the `swift-crypto` package (`import Crypto`), which exposes an identical API. A `CryptoShim.swift` file SHALL re-export the correct module so all other source files import a single unified symbol. The encrypted payload SHALL be stored in `~/.local/share/journal/substitutions.enc`.

#### Scenario: Binary compiles and encrypts on Linux without CryptoKit
- **WHEN** the project is built on Ubuntu 22.04 with the `swift-crypto` dependency present
- **THEN** the binary SHALL compile successfully and AES-GCM-256 encryption of the substitution map SHALL work correctly

---

### Requirement: Key storage uses a platform-adaptive KeyStore protocol
A `KeyStore` protocol SHALL be defined with `store(key:)` and `retrieve() throws -> SymmetricKey` methods. Two concrete implementations SHALL exist:
- `MacOSKeychainStore` (macOS only, `#if os(macOS)`) — stores the key in the macOS Keychain under service `com.user.journal`.
- `FileKeyStore` (all platforms, primary on Linux) — stores the key at `~/.config/journal/.key` with permissions `0600`.

The `ModelClientFactory` SHALL select the correct `KeyStore` implementation based on the current platform at runtime.

#### Scenario: macOS uses Keychain for key storage
- **WHEN** the first entry is captured on macOS
- **THEN** a 256-bit random key SHALL be generated and stored in the macOS Keychain under service `com.user.journal`

#### Scenario: Linux uses a 0600-permission file for key storage
- **WHEN** the first entry is captured on Linux
- **THEN** a 256-bit random key SHALL be generated and written to `~/.config/journal/.key` with permissions `0600`

#### Scenario: Existing key is reused across sessions
- **WHEN** a key already exists in the key store
- **AND** a new entry is captured in a new process invocation
- **THEN** the existing key SHALL be retrieved from the store — no new key SHALL be generated

#### Scenario: FileKeyStore refuses to use a world-readable key file
- **WHEN** `~/.config/journal/.key` exists but has permissions broader than `0600`
- **THEN** the tool SHALL refuse to start and SHALL emit an error instructing the user to run `chmod 0600 ~/.config/journal/.key`

#### Scenario: Substitution map cannot be read without the originating key
- **WHEN** `substitutions.enc` is copied to a machine without the originating key
- **THEN** any attempt to decrypt it SHALL fail and the tool SHALL emit an error rather than returning garbled data

---

### Requirement: ModelClient protocol abstracts all model backends
A `ModelClient` Swift protocol SHALL be defined with at minimum the following methods:
- `redact(text:) async throws -> RedactionResult`
- `tag(entry:existingTags:) async throws -> [String]`

Concrete implementations SHALL be `AppleModelClient` (macOS-only, guarded by `#if canImport(FoundationModels)`), `OllamaModelClient` (cross-platform, supports any Ollama model name), and `RegexOnlyClient` (cross-platform fallback). A factory function SHALL read `config.toml` and return the appropriate concrete type. On Linux the factory SHALL default to `OllamaModelClient` and SHALL never attempt to instantiate `AppleModelClient`.

#### Scenario: AppleModelClient is selected on macOS 26 with Apple Intelligence enabled
- **WHEN** `config.toml` specifies `backend = "apple"` and the runtime is macOS 26+ with Apple Intelligence available
- **THEN** `AppleModelClient` SHALL be instantiated and used for all model calls

#### Scenario: AppleModelClient is never instantiated on Linux
- **WHEN** the binary is compiled and run on Linux
- **THEN** `AppleModelClient` SHALL be excluded at compile time via `#if canImport(FoundationModels)` and the factory SHALL never attempt to instantiate it

#### Scenario: OllamaModelClient is selected when configured
- **WHEN** `config.toml` specifies `backend = "ollama"` and an `ollama_model` value (e.g. `gemma3:4b`)
- **THEN** `OllamaModelClient` SHALL be instantiated; it SHALL make HTTP requests to the configured `ollama_endpoint` using the configured model name

#### Scenario: RegexOnlyClient is used as last resort
- **WHEN** no model backend is reachable at startup
- **THEN** `RegexOnlyClient` SHALL be used, tagging SHALL be skipped, and a one-time warning SHALL be printed to stderr

#### Scenario: MockModelClient can be injected in tests
- **WHEN** a unit test creates a `CaptureCommand` with a `MockModelClient`
- **THEN** no network call or framework call SHALL be made during the test
