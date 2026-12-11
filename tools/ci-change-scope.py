#!/usr/bin/env python3
"""Classify an exact development tree against an ancestor on main."""

import re
import subprocess
import sys


# The HTTP gate copies docs/*.md. The site renders its own catalogue and links
# to benchmark documents on GitHub by path. The gate and site do not read the
# contents of top-level benchmark Markdown. Keep nested proof inputs out of
# this route and preserve every existing link target and file type.
BENCHMARK_MARKDOWN = re.compile(rb"bench/[A-Za-z0-9][A-Za-z0-9_.-]*\.md")
INTERPRETER_SOURCE = re.compile(rb"src/interpreter(?:/[a-z_]+)?\.vva")
REGULAR_MODIFICATION = re.compile(rb":100644 100644 [0-9a-f]+ [0-9a-f]+ M")
COMMIT_ID = re.compile(r"[0-9a-f]{40}")


def change_scope(base, head):
    if not COMMIT_ID.fullmatch(base) or not COMMIT_ID.fullmatch(head):
        return "full"
    if subprocess.run(["git", "merge-base", "--is-ancestor", base, head]).returncode:
        return "full"

    diff = subprocess.check_output(
        ["git", "diff-tree", "--no-commit-id", "--no-renames", "--raw", "-r", "-z", base, head]
    )
    records = diff.split(b"\0")[:-1]
    changes = list(zip(records[::2], records[1::2], strict=True))
    if not changes or any(not REGULAR_MODIFICATION.fullmatch(mode) for mode, _ in changes):
        return "full"
    if all(BENCHMARK_MARKDOWN.fullmatch(path) for _, path in changes):
        for _, path in changes:
            blob = subprocess.check_output(["git", "show", f"{head}:{path.decode('ascii')}"])
            try:
                blob.decode("utf-8")
            except UnicodeDecodeError:
                return "full"
            if b"\0" in blob:
                return "full"
        return "docs"
    if len(changes) == 1 and INTERPRETER_SOURCE.fullmatch(changes[0][1]):
        return "interpreter"
    return "full"


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit("usage: ci-change-scope.py BASE HEAD")
    print(change_scope(*sys.argv[1:]))
