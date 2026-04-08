.DEFAULT_GOAL := build
SWIFT := swift
PYTHON := python3

# ── Build ──────────────────────────────────────────────────────────────────────
.PHONY: build
build:
	$(SWIFT) build -c release

# ── Test ───────────────────────────────────────────────────────────────────────
.PHONY: test
test:
	$(SWIFT) test --filter UnitTests
	$(SWIFT) test --filter IntegrationTests

# ── Lint ───────────────────────────────────────────────────────────────────────
.PHONY: lint
lint:
	swiftformat --lint --config .swiftformat Sources Tests
	swiftlint --config .swiftlint.yml --strict

# ── Clean ──────────────────────────────────────────────────────────────────────
.PHONY: clean
clean:
	$(SWIFT) package clean
	rm -rf .build

# ── Dataset ────────────────────────────────────────────────────────────────────
.PHONY: dataset
dataset:
	@command -v $(PYTHON) >/dev/null 2>&1 || { \
		echo "Error: python3 not found. Install Python 3.13+ (run 'mise install')."; exit 1; }
	@$(PYTHON) -c "import sys; v=sys.version_info; exit(0 if (v.major==3 and v.minor>=13) else 1)" || { \
		echo "Error: Python 3.13+ required. Found $$($(PYTHON) --version)."; exit 1; }
	$(PYTHON) scripts/prepare_dataset.py \
		--input journal-export.jsonl \
		--output-dir dataset/
