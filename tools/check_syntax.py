"""用 tree-sitter 对 Swift 源码做语法校验（Windows 无 Xcode 时的第一道闸）。

用法：python tools/check_syntax.py
"""
from pathlib import Path
import sys

import tree_sitter_swift
from tree_sitter import Language, Parser

ROOT = Path(__file__).resolve().parent.parent
SOURCE_DIRS = [ROOT / "Sources", ROOT / "Tests", ROOT / "Shared", ROOT / "Widget"]


def make_parser() -> Parser:
    language = Language(tree_sitter_swift.language())
    try:
        return Parser(language)
    except TypeError:
        parser = Parser()
        parser.language = language
        return parser


def main() -> int:
    parser = make_parser()
    failures = 0
    files = 0

    for directory in SOURCE_DIRS:
        for path in sorted(directory.rglob("*.swift")):
            files += 1
            data = path.read_bytes()
            tree = parser.parse(data)
            stack = [tree.root_node]
            problems = []
            while stack:
                node = stack.pop()
                if node.type == "ERROR" or node.is_missing:
                    line, col = node.start_point
                    snippet = data.splitlines()[line][:160].decode("utf-8", "replace")
                    problems.append((line + 1, col + 1, snippet))
                stack.extend(node.children)

            if problems:
                failures += 1
                rel = path.relative_to(ROOT)
                print(f"\n{rel}: {len(problems)} problem(s)")
                for line, col, snippet in sorted(problems)[:12]:
                    print(f"  {line}:{col}  {snippet}")

    print(f"\nchecked {files} swift files, {failures} with syntax errors")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
