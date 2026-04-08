## ADDED Requirements

### Requirement: journal export --format jsonl produces valid JSONL
The `journal export` command SHALL accept `--format jsonl` as a valid format flag. Each line of the output SHALL be a self-contained, valid JSON object. The command SHALL exit with status 0 and write to stdout unless `--output <path>` is specified.

#### Scenario: JSONL output has one valid JSON object per line
- **WHEN** `journal export --format jsonl` is run against a database with 10 entries
- **THEN** the output SHALL contain exactly 10 lines and each line SHALL parse as valid JSON with no errors

#### Scenario: Empty database produces zero lines
- **WHEN** `journal export --format jsonl` is run against an empty database
- **THEN** the output SHALL be empty (zero bytes, exit status 0)

---

### Requirement: Each JSONL record has a defined schema
Every JSONL record SHA include the following fields:
- `id` (string, ULID/UUIDv7)
- `created_at` (string, ISO 8601 UTC)
- `question` (string, the redacted entry text)
- `context` (string or null)
- `tags` (array of strings, may be empty)
- `theme` (string or null)
- `confidence` (string: `"high"`, `"medium"`, or `"low"`)
- `source` (string or null)

No raw (unredacted) text SHALL appear in the JSONL output.

#### Scenario: JSONL record contains all required fields
- **WHEN** a JSONL export is produced for an entry that has tags and a theme
- **THEN** each record SHALL contain all eight defined fields with correct types

#### Scenario: JSONL record never contains unredacted text
- **WHEN** an entry was captured with PII in the original question
- **AND** the JSONL export is inspected
- **THEN** the `question` field SHALL contain only the redacted form

---

### Requirement: --since flag filters JSONL export by date
The `journal export` command SHALL accept an optional `--since <YYYY-MM-DD>` flag. When provided, only entries with `created_at` on or after the given date SHALL be included in the output.

#### Scenario: --since filters out older entries
- **WHEN** the database contains entries from January and April 2026
- **AND** `journal export --format jsonl --since 2026-04-01` is run
- **THEN** only April entries SHALL appear in the output

---

### Requirement: prepare_dataset.py filters, deduplicates, and splits the export
`scripts/prepare_dataset.py` SHALL accept a JSONL file as input (via `--input <path>`) and produce `train.jsonl` and `val.jsonl` as output (via `--output-dir <path>`). It SHALL perform three operations in order:
1. Filter: retain only entries where `confidence` is `"high"`.
2. Deduplicate: remove entries whose normalized question (lowercased, whitespace-collapsed) hashes to the same SHA-256 as a previously seen entry.
3. Split: stratified 90/10 split into training and validation sets.

#### Scenario: Low-confidence entries are excluded
- **WHEN** the input JSONL contains 3 entries with `confidence: "low"` and 7 with `confidence: "high"`
- **THEN** the combined output of `train.jsonl` and `val.jsonl` SHALL contain exactly 7 records

#### Scenario: Near-duplicate entries are deduplicated
- **WHEN** the input contains two entries whose normalized question text is identical
- **THEN** only one of the two SHALL appear in the output

#### Scenario: Output is split approximately 90/10
- **WHEN** the filtered deduplicated set contains 100 entries
- **THEN** `train.jsonl` SHALL contain 90 entries and `val.jsonl` SHALL contain 10 entries (±1 for rounding)

---

### Requirement: prepare_dataset.py formats records as SFT pairs
Each record in `train.jsonl` and `val.jsonl` SHALL be formatted as a supervised fine-tuning pair:
```json
{"prompt": "<redacted question>", "completion": "<comma-separated tags>"}
```
The `completion` field SHALL be the entry's tags joined with `", "`. If an entry has no tags, the record SHALL be omitted from the output.

#### Scenario: Tags are serialized as comma-separated completion
- **WHEN** an entry has tags `["language models", "hallucination"]`
- **THEN** the SFT record SHALL have `"completion": "language models, hallucination"`

#### Scenario: Entries with no tags are excluded from SFT output
- **WHEN** an entry has an empty `tags` array
- **THEN** no record SHALL be written for it in either `train.jsonl` or `val.jsonl`

---

### Requirement: prepare_dataset.py has a pytest test suite
A `tests/test_prepare_dataset.py` file SHALL exist alongside the script. It SHALL use `pytest` and test each of the three pipeline stages (filter, deduplicate, split) using synthetic JSONL fixtures. The CI `python-ci` job SHALL run `pytest tests/` and fail if any test fails.

#### Scenario: pytest suite passes against included fixtures
- **WHEN** `pytest tests/` is run in the repository root with Python 3.13+ and `pytest` installed
- **THEN** all tests in `tests/test_prepare_dataset.py` SHALL pass

#### Scenario: CI python-ci job reports test failures
- **WHEN** a change to `prepare_dataset.py` breaks one of the pytest tests
- **THEN** the `python-ci` GitHub Actions job SHALL fail and display the failing test name and assertion error

---

### Requirement: JSONL export and dataset pipeline are documented
The README SHALL include a section titled "ML Data Pipeline" that explains: how to run `journal export --format jsonl`, how to run `make dataset`, and what `train.jsonl` / `val.jsonl` can be used for (local LoRA fine-tuning examples via Ollama or MLX).

#### Scenario: ML Data Pipeline section exists in README
- **WHEN** the README is inspected
- **THEN** a section titled "ML Data Pipeline" SHALL exist and SHALL contain commands for both the export step and the `make dataset` step
