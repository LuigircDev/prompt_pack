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
