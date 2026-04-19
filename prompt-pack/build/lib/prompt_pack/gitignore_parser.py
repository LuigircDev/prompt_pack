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
