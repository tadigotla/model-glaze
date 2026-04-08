## ADDED Requirements

### Requirement: Unit tests use swift-testing and cover Core and Redaction at ≥80%
Unit tests SHALL be written using the `swift-testing` framework (`import Testing`). They SHALL cover `Sources/Core` and `Sources/Redaction` at a minimum of 80% line coverage. Unit tests SHALL have no I/O, no network calls, and no disk writes; all external dependencies SHALL be injected via protocols and replaced with fakes or mocks.

#### Scenario: Unit tests pass with no network or disk access
- **WHEN** unit tests are run in a sandboxed environment with no network and a read-only filesystem
- **THEN** all unit tests SHALL pass

#### Scenario: Coverage threshold is verified in CI
- **WHEN** the `test-macos` CI job completes
- **THEN** the job SHALL compute line coverage for `Sources/Core` and `Sources/Redaction` and fail if coverage is below 80%

---

### Requirement: Regex redaction pass is table-driven tested
The regex redaction pass SHALL have a dedicated test suite consisting of parameterized test cases covering each PII category: email addresses, phone numbers (international formats), credit card numbers (Luhn-validated), SSN-style IDs, IP addresses, URL query parameters, and long hex strings. Each category SHALL have at least one positive (should redact) and one negative (should not redact) case.

#### Scenario: Email address is redacted
- **WHEN** the regex pass processes the text `"email me at tarun@example.com tomorrow"`
- **THEN** the output SHALL contain `[EMAIL]` in place of `tarun@example.com`

#### Scenario: Plain domain is not redacted
- **WHEN** the regex pass processes the text `"visit apple.com for more info"`
- **THEN** the output SHALL preserve `apple.com` unchanged

---

### Requirement: Model JSON parsing is tested for all output shapes
The `ModelClient` JSON parsing logic SHALL be tested with unit tests covering: valid structured output, partial output (missing optional fields), malformed JSON, and JSON that does not match the expected schema. Tests SHALL use `MockModelClient` returning canned strings.

#### Scenario: Valid redaction JSON is parsed successfully
- **WHEN** `MockModelClient` returns a well-formed redaction JSON string
- **THEN** `AppleModelClient`'s (or `OllamaModelClient`'s) JSON parser SHALL produce a `RedactionResult` with the correct `redacted_text` and `substitutions`

#### Scenario: Malformed JSON triggers a recoverable error, not a crash
- **WHEN** `MockModelClient` returns an invalid JSON string
- **THEN** the capture flow SHALL fall back to regex-only redaction and log a warning; it SHALL NOT crash or throw an unhandled error to the user

---

### Requirement: Substitution map round-trips through encryption
The substitution map encode and decrypt cycle SHALL be tested end-to-end in unit tests using an in-memory key (not the Keychain). A round-trip test SHALL verify that `encrypt(map) → decrypt(ciphertext)` produces a map equal to the original.

#### Scenario: Round-trip preserves all substitution entries
- **WHEN** a substitution map with 10 entries is encrypted with a known test key and then decrypted
- **THEN** the decrypted map SHALL have exactly 10 entries matching the original values

---

### Requirement: Integration tests run CLI commands against a temporary database
Integration tests SHALL invoke the compiled `journal` binary (or call the Core library directly) against a temporary `entries.db` created in a test-scoped temporary directory. The temporary database SHALL be deleted after each test. Integration tests SHALL be in a separate `IntegrationTests` target in `Package.swift`.

#### Scenario: Captured entry appears in list output
- **WHEN** an integration test runs `journal capture "why do stars twinkle?"` against a temp DB
- **AND** then runs `journal list`
- **THEN** the output SHALL contain the redacted form of the question

#### Scenario: Search returns the captured entry
- **WHEN** an integration test captures an entry containing the word "parallax"
- **AND** runs `journal search "parallax"`
- **THEN** the entry SHALL appear in the search results

---

### Requirement: CLI output format is validated with snapshot tests
The `journal list`, `journal show`, and `journal export --format markdown` commands SHALL have snapshot tests using `swift-snapshot-testing`. Snapshots SHALL be committed to the repository. A mismatch SHALL fail the test with a diff.

#### Scenario: list output matches committed snapshot
- **WHEN** a snapshot test for `journal list` is run against a known fixture database
- **THEN** the captured stdout SHALL match the committed snapshot file exactly

#### Scenario: Snapshot update mode regenerates the reference file
- **WHEN** a snapshot test is run with `RECORD_SNAPSHOTS=1` in the environment
- **THEN** the reference snapshot file SHALL be overwritten with the current output

---

### Requirement: E2E tests run the full capture-to-export flow on macOS
E2E tests SHALL run only on the macOS GitHub Actions runner (gated by a `#if os(macOS)` or a CI environment variable). They SHALL perform a complete flow: capture multiple entries with different sources and tags, search by tag, export as JSONL, and verify the output files contain the expected entries.

#### Scenario: Full capture-search-export flow succeeds
- **WHEN** an E2E test captures 5 entries, searches for one by keyword, and exports to JSONL
- **THEN** the search result SHALL contain the expected entry AND the JSONL export SHALL contain all 5 entries with valid JSON per line

---

### Requirement: Ollama integration tests are skipped when Docker is unavailable
Any test that depends on the Ollama container SHALL be annotated or guarded such that it is skipped (not failed) when `OLLAMA_TEST=1` is not set in the environment.

#### Scenario: Ollama tests are skipped in local development
- **WHEN** `make test` is run without the `OLLAMA_TEST=1` environment variable
- **THEN** Ollama-dependent tests SHALL emit a skip message and the overall test run SHALL still succeed

#### Scenario: Ollama tests run in CI Linux job
- **WHEN** the CI Linux job runs integration tests with `OLLAMA_TEST=1`
- **THEN** all Ollama-dependent tests SHALL execute against the running Docker container
