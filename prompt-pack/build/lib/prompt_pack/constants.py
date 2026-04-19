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
