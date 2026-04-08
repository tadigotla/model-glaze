#!/usr/bin/env python3
"""
prepare_dataset.py — Converts curiosity-journal JSONL export to SFT training pairs.

Usage:
    journal export --format jsonl | python3 scripts/prepare_dataset.py
    python3 scripts/prepare_dataset.py --input data/export.jsonl --output data/
    python3 scripts/prepare_dataset.py --help

Output files:
    <output-dir>/train.jsonl
    <output-dir>/val.jsonl

SFT record schema:
    {
      "prompt": "<system instruction + context>",
      "completion": "<expected question + tags>"
    }
"""

from __future__ import annotations

import argparse
import json
import random
import sys
from pathlib import Path
from typing import Any

# ── helpers ────────────────────────────────────────────────────────────────────

SYSTEM_PROMPT = (
    "You are a brilliant-friend assistant that helps the user explore their curiosity. "
    "Engage with the following journal context and suggest related questions."
)


def make_sft_record(entry: dict[str, Any]) -> dict[str, str] | None:
    """Convert one export record into an SFT (prompt, completion) pair."""
    question = entry.get("question", "").strip()
    if not question:
        return None
    context = entry.get("context") or ""
    tags = entry.get("tags") or []

    prompt_parts = [SYSTEM_PROMPT]
    if context:
        prompt_parts.append(f"Context: {context}")
    if tags:
        prompt_parts.append(f"Topics: {', '.join(tags)}")
    prompt_parts.append("Question:")

    completion_parts = [question]
    if tags:
        completion_parts.append(f"[tags: {', '.join(tags)}]")

    return {
        "prompt": "\n".join(prompt_parts),
        "completion": "\n".join(completion_parts),
    }


def load_jsonl(source: Path | None) -> list[dict[str, Any]]:
    """Read JSONL from a file, or stdin if source is None."""
    lines: list[str]
    if source:
        lines = source.read_text(encoding="utf-8").splitlines()
    else:
        lines = sys.stdin.read().splitlines()
    records = []
    for line in lines:
        line = line.strip()
        if not line:
            continue
        try:
            records.append(json.loads(line))
        except json.JSONDecodeError as exc:
            print(f"Warning: skipping malformed line — {exc}", file=sys.stderr)
    return records


def write_jsonl(records: list[dict[str, Any]], path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8") as fh:
        for rec in records:
            fh.write(json.dumps(rec, ensure_ascii=False) + "\n")
    print(f"Wrote {len(records)} records → {path}")


# ── main ───────────────────────────────────────────────────────────────────────


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Prepare SFT dataset from curiosity-journal JSONL export."
    )
    parser.add_argument(
        "--input",
        type=Path,
        default=None,
        help="Path to JSONL export file. Reads from stdin when omitted.",
    )
    parser.add_argument(
        "--output",
        type=Path,
        default=Path("data"),
        help="Output directory for train.jsonl and val.jsonl (default: ./data).",
    )
    parser.add_argument(
        "--val-split",
        type=float,
        default=0.1,
        help="Fraction of records reserved for validation (default: 0.10).",
    )
    parser.add_argument(
        "--seed",
        type=int,
        default=42,
        help="Random seed for reproducible splits (default: 42).",
    )
    args = parser.parse_args(argv)

    if not 0 < args.val_split < 1:
        print(f"Error: --val-split must be in (0, 1), got {args.val_split}", file=sys.stderr)
        return 1

    raw_records = load_jsonl(args.input)
    if not raw_records:
        print("Error: no input records found.", file=sys.stderr)
        return 1

    sft_records = [r for entry in raw_records if (r := make_sft_record(entry)) is not None]
    if not sft_records:
        print("Error: no valid SFT records produced.", file=sys.stderr)
        return 1

    rng = random.Random(args.seed)
    rng.shuffle(sft_records)

    split_idx = max(1, int(len(sft_records) * (1 - args.val_split)))
    train_records = sft_records[:split_idx]
    val_records = sft_records[split_idx:]

    write_jsonl(train_records, args.output / "train.jsonl")
    write_jsonl(val_records, args.output / "val.jsonl")

    print(
        f"Total: {len(sft_records)}  Train: {len(train_records)}  Val: {len(val_records)}"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
