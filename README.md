# Curiosity Journal

A local-first CLI tool that captures the questions you ask and builds a private, searchable map of your curiosity — all processed on-device, nothing ever leaving your machine.

## Local Development

### Prerequisites

- [mise](https://mise.jdx.dev/) — manages Swift and Python toolchain versions
- [pre-commit](https://pre-commit.com/) — manages git hooks

### Setup

```bash
# 1. Install toolchains (Swift 6.0 + Python 3.13)
mise install

# 2. Install git hooks
pre-commit install

# 3. Build
make build

# 4. Run tests
make test
```

The compiled binary will be at `.build/release/journal`.

### Common commands

```bash
make build    # compile release binary
make test     # run unit + integration tests (no Docker required)
make lint     # swiftlint + swiftformat check
make clean    # clean build artifacts
make dataset  # run ML dataset preparation script (requires Python 3.13+)
```

## Usage

```bash
# Capture
journal "why do small models hallucinate more?"
journal "..." --context "reading about 3B models" --source reading
journal          # opens $EDITOR

# Review
journal list
journal list --today | --week | --tag "language models"
journal search "hallucination"
journal show <id>
journal show <id> --reveal   # un-redacts via key store (requires auth on macOS)

# Themes
journal themes
journal themes --recompute
journal timeline

# Export
journal export --format markdown
journal export --format json --since 2026-01-01
journal export --format jsonl > export.jsonl
```

## ML Data Pipeline

Export your accumulated entries for local model fine-tuning:

```bash
# Step 1: Export to JSONL
journal export --format jsonl > journal-export.jsonl

# Step 2: Prepare SFT dataset (filter, deduplicate, split 90/10)
make dataset
# Produces: dataset/train.jsonl and dataset/val.jsonl

# Step 3: Fine-tune (example with Ollama)
# Create a Modelfile referencing train.jsonl and run:
#   ollama create my-journal-tagger -f Modelfile
```

The `train.jsonl` / `val.jsonl` files are standard SFT pairs:
```json
{"prompt": "why do small models hallucinate more?", "completion": "language models, hallucination"}
```
Compatible with HuggingFace `trl`, MLX LoRA, Unsloth, or any tool that accepts JSONL SFT pairs.

## Configuration

```toml
# ~/.config/journal/config.toml

[model]
backend = "apple"          # "apple" (macOS 26+) or "ollama"
ollama_model = "llama3.2:3b"
ollama_endpoint = "http://localhost:11434"
```

On Linux, `backend` is always `ollama` regardless of this setting.

## CI Dependencies

CI uses Docker for two purposes:
1. **Ollama container** — runs the `llama3.2:3b` model for Ollama fallback integration tests
2. **SQLite fixture container** — pre-populates a test database for integration/E2E tests

Docker is **not** required for local development. `make test` skips Ollama-dependent tests unless `OLLAMA_TEST=1` is set.
