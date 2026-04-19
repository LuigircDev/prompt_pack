# prompt-pack

Command line tool that packs an entire project into a single LLM-optimized prompt. It walks the file tree, respects `.gitignore`, excludes binaries and irrelevant files, and generates a single block of text ready to paste into a chat with a language model.

No external dependencies. Python 3.7+ standard library only.


## Problem it solves

When using a corporate chat to communicate with an LLM and there is no way to connect your repository, you need to pass the project context manually. Copying files one by one is slow and error prone. This tool automates that process by generating a single text with the project structure and the content of every file.


## Installation

From the project directory:

```bash
pip install .
