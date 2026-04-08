## ADDED Requirements

### Requirement: The production journal binary is never containerized
No `Dockerfile` SHALL be created for the `journal` binary. The binary requires macOS Keychain and `FoundationModels`, which are host-only. Any attempt to run the binary inside a container SHALL not be supported and SHALL not be documented as a usage pattern.

#### Scenario: Repository contains no Dockerfile for the main binary
- **WHEN** the repository root and `Sources/` directory are inspected
- **THEN** no `Dockerfile` targeting the `journal` binary SHALL exist

---

### Requirement: docker-compose.ci.yml defines the Ollama CI service
A `docker-compose.ci.yml` file SHALL be present at the repository root. It SHALL define a service named `ollama` using the `ollama/ollama:latest` image, exposed on port `11434`, with a health check that polls `GET /api/tags` until the service is ready.

#### Scenario: Ollama service starts and responds to health check
- **WHEN** `docker compose -f docker-compose.ci.yml up -d ollama` is run in CI
- **THEN** the health check SHALL pass within 60 seconds and the service SHALL return HTTP 200 on `GET http://localhost:11434/api/tags`

#### Scenario: llama3.2:3b is pulled before integration tests run
- **WHEN** the CI Linux job starts integration tests
- **THEN** a step SHALL run `ollama pull llama3.2:3b` against the running container before any test that depends on the model executes

---

### Requirement: docker-compose.ci.yml MAY define a SQLite fixture service
The `docker-compose.ci.yml` MAY define an optional `db-fixture` service using `python:3.13-slim` that pre-populates a temporary `entries.db` with synthetic test data. This service SHALL be used only for integration and E2E test setup and SHALL NOT be required for unit tests.

#### Scenario: db-fixture service produces a valid entries.db
- **WHEN** `docker compose -f docker-compose.ci.yml run db-fixture`  is executed
- **THEN** an `entries.db` file SHALL be produced at the path mounted into the container, containing at least 100 synthetic entries with valid schema

#### Scenario: Unit tests do not depend on the db-fixture service
- **WHEN** unit tests are run with no Docker daemon available
- **THEN** all unit tests SHALL pass without attempting to start or connect to the `db-fixture` service

---

### Requirement: Docker is not required for local development
A developer SHALL be able to build, run, and test the project locally without Docker installed. Docker-dependent tests SHALL be skipped gracefully when the Docker daemon is not running.

#### Scenario: make test skips Ollama-dependent tests locally
- **WHEN** `make test` is run on a developer machine without a running Docker daemon
- **THEN** tests annotated with `@OllamaRequired` (or equivalent skip guard) SHALL be skipped with a message indicating Docker/Ollama is not available, and the remaining tests SHALL pass

#### Scenario: README documents Docker as optional CI tooling only
- **WHEN** the README setup section is read
- **THEN** Docker SHALL be listed under "CI dependencies" and SHALL NOT appear in the "Local development" setup steps
