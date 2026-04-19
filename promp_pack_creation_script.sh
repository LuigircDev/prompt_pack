#!/bin/bash

# Creates the prompt-pack project structure with all files

PROJECT_DIR="prompt-pack"

echo "Creating project structure..."

mkdir -p "$PROJECT_DIR/prompt_pack"

# ──────────────────────────────────────────────
# pyproject.toml
# ──────────────────────────────────────────────
cat > "$PROJECT_DIR/pyproject.toml" << 'EOF'
[build-system]
requires = ["setuptools>=64.0", "wheel"]
build-backend = "setuptools.build_meta"

[project]
name = "prompt-pack"
version = "1.0.0"
description = "Pack an entire project into a single LLM-optimized prompt"
readme = "README.md"
requires-python = ">=3.7"
license = {text = "MIT"}
keywords = ["llm", "prompt", "cli", "context", "ai"]
classifiers = [
    "Development Status :: 4 - Beta",
    "Environment :: Console",
    "Intended Audience :: Developers",
    "License :: OSI Approved :: MIT License",
    "Programming Language :: Python :: 3",
    "Topic :: Software Development :: Documentation",
]

[project.scripts]
prompt-pack = "prompt_pack.cli:main"

[tool.setuptools.packages.find]
include = ["prompt_pack*"]
EOF

# ──────────────────────────────────────────────
# prompt_pack/__init__.py
# ──────────────────────────────────────────────
cat > "$PROJECT_DIR/prompt_pack/__init__.py" << 'EOF'
"""prompt-pack: Pack an entire project into a single LLM-optimized prompt."""

__version__ = "1.0.0"
EOF

# ──────────────────────────────────────────────
# prompt_pack/constants.py
# ──────────────────────────────────────────────
cat > "$PROJECT_DIR/prompt_pack/constants.py" << 'EOF'
"""Constants used across the tool."""

EXTENSION_LANG = {
    ".py": "python", ".js": "javascript", ".ts": "typescript",
    ".jsx": "jsx", ".tsx": "tsx", ".java": "java",
    ".kt": "kotlin", ".go": "go", ".rs": "rust",
    ".rb": "ruby", ".php": "php", ".cs": "csharp",
    ".cpp": "cpp", ".c": "c", ".h": "c", ".hpp": "cpp",
    ".swift": "swift", ".dart": "dart", ".scala": "scala",
    ".sh": "bash", ".bash": "bash", ".zsh": "zsh",
    ".ps1": "powershell", ".html": "html", ".htm": "html",
    ".css": "css", ".scss": "scss", ".sass": "sass",
    ".less": "less", ".xml": "xml", ".json": "json",
    ".yaml": "yaml", ".yml": "yaml", ".toml": "toml",
    ".ini": "ini", ".md": "markdown", ".sql": "sql",
    ".graphql": "graphql", ".proto": "protobuf",
    ".tf": "terraform", ".hcl": "hcl", ".lua": "lua",
    ".vue": "vue", ".svelte": "svelte", ".r": "r",
    ".ex": "elixir", ".exs": "elixir", ".erl": "erlang",
    ".hs": "haskell", ".clj": "clojure", ".rst": "rst",
}

SPECIAL_FILENAMES = {
    "dockerfile": "dockerfile",
    "makefile": "makefile",
    "cmakelists.txt": "cmake",
    "jenkinsfile": "groovy",
    ".env": "bash",
    ".env.example": "bash",
}

BINARY_EXTENSIONS = {
    ".png", ".jpg", ".jpeg", ".gif", ".bmp", ".ico", ".svg", ".webp",
    ".woff", ".woff2", ".ttf", ".eot", ".otf",
    ".mp3", ".mp4", ".wav", ".avi", ".mkv", ".mov", ".flac", ".ogg",
    ".pdf", ".doc", ".docx", ".xls", ".xlsx", ".ppt", ".pptx",
    ".zip", ".tar", ".gz", ".rar", ".7z", ".bz2", ".xz",
    ".exe", ".dll", ".so", ".dylib", ".o", ".a",
    ".class", ".jar", ".war",
    ".sqlite", ".db", ".sqlite3",
    ".pyc", ".pyo", ".wasm", ".img", ".iso", ".dmg",
}

DEFAULT_EXCLUDES = [
    ".git", "__pycache__", "node_modules", ".next", ".nuxt",
    "dist", "build", ".eggs", "*.egg-info", ".tox",
    ".venv", "venv", "env",
    ".idea", ".vscode", ".vs",
    ".DS_Store", "Thumbs.db",
    "package-lock.json", "yarn.lock", "pnpm-lock.yaml",
    "poetry.lock", "Pipfile.lock", "composer.lock",
    "Gemfile.lock", "Cargo.lock",
    "*.min.js", "*.min.css", "*.map",
    "coverage", ".coverage", "htmlcov",
    ".pytest_cache", ".mypy_cache", ".ruff_cache",
    ".terraform", ".gradle", "target",
]
EOF

# ──────────────────────────────────────────────
# prompt_pack/gitignore_parser.py
# ──────────────────────────────────────────────
cat > "$PROJECT_DIR/prompt_pack/gitignore_parser.py" << 'EOF'
"""Parses .gitignore files and evaluates whether a path should be ignored."""

import fnmatch
from pathlib import Path
from typing import List, Tuple


class GitignoreParser:

    def __init__(self, root: Path):
        self.root = root
        self.patterns: List[Tuple[str, bool]] = []
        self._load(root / ".gitignore")

    def _load(self, path: Path):
        if not path.exists():
            return
        try:
            with open(path, "r", encoding="utf-8", errors="ignore") as f:
                for raw_line in f:
                    line = raw_line.strip()
                    if not line or line.startswith("#"):
                        continue

                    negation = line.startswith("!")
                    if negation:
                        line = line[1:]

                    line = line.strip("/")
                    self.patterns.append((line, negation))
        except IOError:
            pass

    def is_ignored(self, rel_path: str) -> bool:
        result = False
        parts = Path(rel_path).parts

        for pattern, negation in self.patterns:
            matched = False

            if fnmatch.fnmatch(rel_path, pattern):
                matched = True

            if not matched:
                for part in parts:
                    if fnmatch.fnmatch(part, pattern):
                        matched = True
                        break

            if not matched and "**" in pattern:
                simple = pattern.replace("**/", "*/").replace("**", "*")
                if fnmatch.fnmatch(rel_path, simple):
                    matched = True

            if matched:
                result = not negation

        return result
EOF

# ──────────────────────────────────────────────
# prompt_pack/packer.py
# ──────────────────────────────────────────────
cat > "$PROJECT_DIR/prompt_pack/packer.py" << 'EOF'
"""Core engine: scans, filters and generates the output."""

import fnmatch
import re
from pathlib import Path
from typing import List, Optional

from .constants import (
    BINARY_EXTENSIONS,
    DEFAULT_EXCLUDES,
    EXTENSION_LANG,
    SPECIAL_FILENAMES,
)
from .gitignore_parser import GitignoreParser


class PromptPacker:

    def __init__(self, root: str, config: dict):
        self.root = Path(root).resolve()
        self.config = config
        self.gitignore = GitignoreParser(self.root)
        self.files: List[Path] = []

        self.exclude_patterns = list(DEFAULT_EXCLUDES)
        self.exclude_patterns.extend(config.get("exclude_extra", []))

        self.include_only: List[str] = config.get("include_only", [])
        self.max_tokens: int = config.get("max_tokens", 100_000)
        self.collapse_blanks: bool = config.get("collapse_blank_lines", True)
        self.max_file_lines: Optional[int] = config.get("max_file_lines", None)

    # -- filters ------------------------------------------------

    def _is_excluded(self, rel_path: str, is_dir: bool = False) -> bool:
        if self.gitignore.is_ignored(rel_path):
            return True

        parts = Path(rel_path).parts
        for pattern in self.exclude_patterns:
            if fnmatch.fnmatch(rel_path, pattern):
                return True
            for part in parts:
                if fnmatch.fnmatch(part, pattern):
                    return True

        if self.include_only:
            matched = False
            for inc in self.include_only:
                inc = inc.rstrip("/")
                if rel_path.startswith(inc) or rel_path == inc:
                    matched = True
                    break
                if is_dir and inc.startswith(rel_path):
                    matched = True
                    break
            if not matched:
                return True

        return False

    def _is_binary(self, filepath: Path) -> bool:
        if filepath.suffix.lower() in BINARY_EXTENSIONS:
            return True
        try:
            with open(filepath, "rb") as f:
                chunk = f.read(1024)
                return b"\x00" in chunk
        except (IOError, OSError):
            return True

    # -- scanning -----------------------------------------------

    def scan(self):
        self.files = []
        self._scan_dir(self.root, "")

    def _scan_dir(self, dirpath: Path, prefix: str):
        try:
            entries = sorted(
                dirpath.iterdir(),
                key=lambda e: (not e.is_dir(), e.name.lower()),
            )
        except PermissionError:
            return

        for entry in entries:
            rel = f"{prefix}/{entry.name}".lstrip("/")

            if entry.is_dir():
                if not self._is_excluded(rel, is_dir=True):
                    self._scan_dir(entry, rel)
            elif entry.is_file():
                if not self._is_excluded(rel) and not self._is_binary(entry):
                    self.files.append(entry)

    # -- tree ---------------------------------------------------

    def build_tree(self) -> str:
        if not self.files:
            return "(empty project)"

        tree: dict = {}
        for f in self.files:
            parts = f.relative_to(self.root).parts
            node = tree
            for p in parts:
                node = node.setdefault(p, {})

        lines: list = []
        self._tree_lines(tree, "", lines)
        return "\n".join(lines)

    def _tree_lines(self, tree: dict, prefix: str, lines: list):
        items = sorted(tree.keys(), key=lambda x: (not bool(tree[x]), x.lower()))
        for i, name in enumerate(items):
            is_last = i == len(items) - 1
            connector = "└── " if is_last else "├── "
            suffix = "/" if tree[name] else ""
            lines.append(f"{prefix}{connector}{name}{suffix}")
            if tree[name]:
                ext = "    " if is_last else "│   "
                self._tree_lines(tree[name], prefix + ext, lines)

    # -- content helpers ----------------------------------------

    @staticmethod
    def _get_lang(filepath: Path) -> str:
        name_lower = filepath.name.lower()
        if name_lower in SPECIAL_FILENAMES:
            return SPECIAL_FILENAMES[name_lower]
        return EXTENSION_LANG.get(filepath.suffix.lower(), "")

    def _process_content(self, raw: str) -> str:
        text = raw
        if self.collapse_blanks:
            text = re.sub(r"\n{3,}", "\n\n", text)
        text = "\n".join(line.rstrip() for line in text.splitlines())
        text = text.strip()
        if self.max_file_lines:
            lines = text.splitlines()
            if len(lines) > self.max_file_lines:
                text = "\n".join(lines[: self.max_file_lines])
                remaining = len(lines) - self.max_file_lines
                text += f"\n\n... ({remaining} more lines)"
        return text

    # -- main output --------------------------------------------

    def build_output(self) -> str:
        out: list = []

        out.append(f"# Project: {self.root.name}\n")
        out.append("## Structure\n")
        out.append("```")
        out.append(self.build_tree())
        out.append("```\n")
        out.append("## Files\n")

        for fp in self.files:
            rel = fp.relative_to(self.root)
            lang = self._get_lang(fp)

            try:
                raw = fp.read_text(encoding="utf-8", errors="ignore")
            except (IOError, OSError):
                continue

            content = self._process_content(raw)

            out.append(f"### `{rel}`\n")
            out.append(f"```{lang}")
            out.append(content)
            out.append("```\n")

        return "\n".join(out)

    # -- token estimation ---------------------------------------

    @staticmethod
    def estimate_tokens(text: str) -> int:
        return len(text) // 4

    # -- run ----------------------------------------------------

    def run(self) -> str:
        self.scan()

        if not self.files:
            return "No files found to pack."

        output = self.build_output()
        tokens = self.estimate_tokens(output)

        stats = [
            "---",
            f"{len(self.files)} files | ~{tokens:,} tokens | {len(output):,} chars",
        ]
        if tokens > self.max_tokens:
            stats.append(
                f"Exceeds the {self.max_tokens:,} token limit. "
                "Use --only or --exclude to reduce."
            )

        output += "\n" + "\n".join(stats) + "\n"
        return output
EOF

# ──────────────────────────────────────────────
# prompt_pack/cli.py
# ──────────────────────────────────────────────
cat > "$PROJECT_DIR/prompt_pack/cli.py" << 'EOF'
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
EOF

# ──────────────────────────────────────────────
# README.md
# ──────────────────────────────────────────────
cat > "$PROJECT_DIR/README.md" << 'EOF'
# prompt-pack

Command line tool that packs an entire project into a single LLM-optimized prompt. It walks the file tree, respects `.gitignore`, excludes binaries and irrelevant files, and generates a single block of text ready to paste into a chat with a language model.

No external dependencies. Python 3.7+ standard library only.


## Problem it solves

When using a corporate chat to communicate with an LLM and there is no way to connect your repository, you need to pass the project context manually. Copying files one by one is slow and error prone. This tool automates that process by generating a single text with the project structure and the content of every file.


## Installation

From the project directory:

```bash
pip install .