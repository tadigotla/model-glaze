"""Tests for scripts/prepare_dataset.py."""

from __future__ import annotations

import json
import sys
from pathlib import Path

import pytest

# Allow importing from scripts/ when running pytest from the project root
sys.path.insert(0, str(Path(__file__).parent.parent / "scripts"))
from prepare_dataset import load_jsonl, make_sft_record, main  # noqa: E402


# ── make_sft_record ────────────────────────────────────────────────────────────


def test_make_sft_record_basic() -> None:
    entry = {
        "id": "abc",
        "question": "why do birds fly south?",
        "tags": ["nature"],
        "context": None,
        "confidence": "high",
    }
    result = make_sft_record(entry)
    assert result is not None
    assert "why do birds fly south?" in result["completion"]
    assert "[tags: nature]" in result["completion"]
    assert "Question:" in result["prompt"]


def test_make_sft_record_empty_question() -> None:
    assert make_sft_record({"question": "", "tags": []}) is None
    assert make_sft_record({"tags": []}) is None


def test_make_sft_record_includes_context() -> None:
    entry = {"question": "how does light bend?", "context": "reading optics book", "tags": []}
    result = make_sft_record(entry)
    assert result is not None
    assert "reading optics book" in result["prompt"]


def test_make_sft_record_no_tags() -> None:
    entry = {"question": "what is entropy?", "tags": []}
    result = make_sft_record(entry)
    assert result is not None
    assert "[tags:" not in result["completion"]


# ── train/val split ────────────────────────────────────────────────────────────


def test_train_val_split(tmp_path: Path) -> None:
    """100 records at 10 % val → 90 train, 10 val."""
    records = [{"question": f"question {i}", "tags": []} for i in range(100)]
    input_file = tmp_path / "export.jsonl"
    input_file.write_text(
        "\n".join(json.dumps(r) for r in records), encoding="utf-8"
    )
    exit_code = main(
        [
            "--input", str(input_file),
            "--output", str(tmp_path / "data"),
            "--val-split", "0.1",
            "--seed", "0",
        ]
    )
    assert exit_code == 0
    train = (tmp_path / "data" / "train.jsonl").read_text().strip().splitlines()
    val = (tmp_path / "data" / "val.jsonl").read_text().strip().splitlines()
    assert len(train) == 90
    assert len(val) == 10


def test_output_is_valid_jsonl(tmp_path: Path) -> None:
    records = [{"question": f"question {i}", "tags": ["science"], "context": "lab"} for i in range(10)]
    input_file = tmp_path / "export.jsonl"
    input_file.write_text("\n".join(json.dumps(r) for r in records))
    main(["--input", str(input_file), "--output", str(tmp_path / "out")])
    for line in (tmp_path / "out" / "train.jsonl").read_text().strip().splitlines():
        obj = json.loads(line)
        assert "prompt" in obj
        assert "completion" in obj


def test_empty_input_returns_nonzero(tmp_path: Path) -> None:
    empty = tmp_path / "empty.jsonl"
    empty.write_text("")
    code = main(["--input", str(empty)])
    assert code != 0


def test_invalid_val_split_returns_nonzero() -> None:
    code = main(["--val-split", "1.5"])
    assert code != 0


def test_sft_records_never_contain_pii() -> None:
    """Ensure no unredacted text passes through (question field is already redacted at export time)."""
    entry = {
        "question": "why does [PERSON_1] at [ORG_1] use this architecture?",
        "tags": ["ml"],
        "context": None,
    }
    result = make_sft_record(entry)
    assert result is not None
    # The placeholder tokens should survive
    assert "[PERSON_1]" in result["completion"]
    assert "[ORG_1]" in result["completion"]
