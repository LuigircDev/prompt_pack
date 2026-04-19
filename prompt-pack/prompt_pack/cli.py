"""Command line interface."""

import json
import sys
import argparse
from pathlib import Path

from . import __version__
from .packer import PromptPacker


def load_config(root: Path, args) -> dict:
    config = {
        "exclude_extra": [],
        "include_only": [],
        "max_tokens": 100_000,
        "collapse_blank_lines": True,
        "max_file_lines": None,
    }

    rc = root / ".promptpackrc"
    if rc.exists():
        try:
            with open(rc, "r") as f:
                file_cfg = json.load(f)
            config.update(file_cfg)
        except (json.JSONDecodeError, IOError) as e:
            print(f"Error reading .promptpackrc: {e}", file=sys.stderr)

    if args.exclude:
        config["exclude_extra"].extend(args.exclude)
    if args.only:
        config["include_only"] = args.only
    if args.max_tokens:
        config["max_tokens"] = args.max_tokens
    if args.max_lines:
        config["max_file_lines"] = args.max_lines

    return config


def main():
    ap = argparse.ArgumentParser(
        prog="prompt-pack",
        description="Pack an entire project into a single LLM-optimized prompt",
    )
    ap.add_argument("path", nargs="?", default=".", help="Path to the project")
    ap.add_argument("--only", nargs="+", metavar="DIR", help="Only include these dirs/files")
    ap.add_argument("--exclude", "-e", nargs="+", metavar="PAT", help="Additional exclude patterns")
    ap.add_argument("--max-tokens", type=int, metavar="N", help="Token limit (default: 100000)")
    ap.add_argument("--max-lines", type=int, metavar="N", help="Max lines per file")
    ap.add_argument("--estimate", action="store_true", help="Only estimate tokens")
    ap.add_argument("-o", "--output", metavar="FILE", help="Save to file instead of stdout")
    ap.add_argument("--version", action="version", version=f"%(prog)s {__version__}")

    args = ap.parse_args()
    root = Path(args.path).resolve()

    if not root.is_dir():
        print(f"'{args.path}' is not a valid directory.", file=sys.stderr)
        sys.exit(1)

    config = load_config(root, args)
    packer = PromptPacker(str(root), config)

    if args.estimate:
        packer.scan()
        total = sum(f.stat().st_size for f in packer.files if f.exists())
        total = int(total * 1.2)
        tokens = total // 4

        print(f"Estimate for '{root.name}':")
        print(f"  Files: {len(packer.files)}")
        print(f"  Characters: ~{total:,}")
        print(f"  Tokens: ~{tokens:,}")
        if tokens > config["max_tokens"]:
            print(f"  Exceeds {config['max_tokens']:,} token limit")
            print("  Use --only or --exclude to reduce")
        return

    output = packer.run()

    if args.output:
        with open(args.output, "w", encoding="utf-8") as f:
            f.write(output)
        tokens = packer.estimate_tokens(output)
        print(f"Saved to '{args.output}' (~{tokens:,} tokens)", file=sys.stderr)
    else:
        print(output)
