## ADDED Requirements

### Requirement: Toolchain versions are pinned via mise
Swift and Python toolchain versions SHALL be pinned using `mise` via a `.mise.toml` file at the repository root. Running `mise install` SHALL install all required runtimes before development begins.

#### Scenario: mise.toml declares Swift and Python versions
- **WHEN** `.mise.toml` is inspected
- **THEN** it SHALL contain entries for both a Swift toolchain version (e.g., `swift = "6.0"`) and Python (e.g., `python = "3.13"`)

#### Scenario: mise install succeeds on a clean machine
- **WHEN** a developer runs `mise install` in the repository root on a machine with only `mise` pre-installed
- **THEN** the correct Swift and Python versions SHALL be installed without manual steps

---

### Requirement: swiftlint enforces code style and safety rules
The project SHALL include a `.swiftlint.yml` configuration file. `swiftlint` SHALL be run as part of `make lint` and as a pre-commit hook. The configuration SHALL enable at minimum: `force_unwrapping`, `force_try`, `implicitly_unwrapped_optional`, and `line_length` rules.

#### Scenario: Force-unwrap triggers a lint error
- **WHEN** code containing `someOptional!` is committed
- **THEN** the pre-commit hook SHALL block the commit and print the rule violation

#### Scenario: make lint exits non-zero on violations
- **WHEN** `make lint` is run against a source file with an active swiftlint violation
- **THEN** the command SHALL exit with a non-zero status code

---

### Requirement: swiftformat enforces deterministic formatting
The project SHALL include a `.swiftformat` configuration file. `swiftformat` SHALL be run as a pre-commit hook (format-in-place) on all changed `.swift` files. The CI `make lint` step SHALL run `swiftformat --lint` (check mode) and fail if formatting is not canonical.

#### Scenario: Unformatted file is auto-fixed on commit
- **WHEN** a developer commits a `.swift` file with non-canonical formatting
- **THEN** the pre-commit hook SHALL reformat the file in place and stage the changes before the commit proceeds

#### Scenario: CI fails on unformatted code
- **WHEN** a pull request contains a `.swift` file that does not match canonical swiftformat output
- **THEN** the CI `lint` job SHALL fail with a diff showing the expected formatting

---

### Requirement: pre-commit framework manages all git hooks
A `.pre-commit-config.yaml` SHALL be present at the repository root and SHALL configure hooks for `swiftformat` (format-in-place) and `swiftlint` (lint-only). Running `pre-commit install` SHALL be included in the developer setup instructions.

#### Scenario: pre-commit hooks run on git commit
- **WHEN** a developer runs `git commit`
- **THEN** `swiftformat` and `swiftlint` SHALL run automatically on staged `.swift` files

#### Scenario: pre-commit install is documented in README
- **WHEN** the README setup section is followed from scratch
- **THEN** running `pre-commit install` SHALL be a listed step before the first commit

---

### Requirement: Makefile provides canonical developer targets
A `Makefile` at the repository root SHALL expose the following targets: `build`, `test`, `lint`, `clean`, `dataset`. Each target SHALL be self-contained (usable without knowing the underlying tool chain commands).

#### Scenario: make build produces the journal binary
- **WHEN** `make build` is run in the repository root
- **THEN** a `journal` binary SHALL be produced in `.build/release/`

#### Scenario: make test runs all non-CI-gated tests
- **WHEN** `make test` is run locally
- **THEN** unit and integration tests (excluding Ollama-container-dependent tests) SHALL run and results SHALL be printed to stdout

#### Scenario: make dataset runs the Python export preparation script
- **WHEN** `make dataset` is run and Python 3.13+ is available
- **THEN** `scripts/prepare_dataset.py` SHALL be invoked with default arguments and produce `train.jsonl` and `val.jsonl`

#### Scenario: make lint runs both swiftlint and swiftformat check
- **WHEN** `make lint` is run
- **THEN** both `swiftlint` and `swiftformat --lint` SHALL be invoked; the target SHALL exit non-zero if either finds violations

---

### Requirement: GitHub Actions CI runs on two platforms
A `.github/workflows/ci.yml` file SHALL define two jobs: `test-macos` (macOS 26 runner) and `test-linux` (Ubuntu latest, uses Docker for Ollama). Both jobs SHALL run on every pull request targeting `main`.

#### Scenario: macOS job tests the Apple model path
- **WHEN** a pull request is opened
- **THEN** the `test-macos` job SHALL build the binary, run `make test`, and execute E2E scenarios that call `AppleModelClient`

#### Scenario: Linux job tests the Ollama fallback path
- **WHEN** a pull request is opened
- **THEN** the `test-linux` job SHALL spin up the Ollama Docker service, run integration tests for `OllamaModelClient`, and tear down the container

#### Scenario: CI fails fast on lint errors
- **WHEN** a pull request introduces a swiftlint or swiftformat violation
- **THEN** both CI jobs SHALL fail at the lint step before reaching the test step
