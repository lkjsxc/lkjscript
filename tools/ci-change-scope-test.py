#!/usr/bin/env python3
import subprocess
import sys
import tempfile
from pathlib import Path


classifier = Path(__file__).with_name("ci-change-scope.py").resolve()

with tempfile.TemporaryDirectory(prefix="ci-change-scope.") as directory:
    root = Path(directory)

    def git(*args):
        return subprocess.check_output(["git", *args], cwd=root, text=True).strip()

    def write(path):
        file = root / path
        file.parent.mkdir(parents=True, exist_ok=True)
        with file.open("a") as output:
            output.write("content\n")

    def commit():
        git("add", "-A")
        git("-c", "user.name=Fixture", "-c", "user.email=fixture@example.invalid",
            "-c", "commit.gpgsign=false", "-c", "core.hooksPath=/dev/null",
            "commit", "-qm", "Fixture")
        return git("rev-parse", "HEAD")

    def check(label, base, head, expected):
        actual = subprocess.check_output(
            [sys.executable, classifier, base, head], cwd=root, text=True
        ).strip()
        if actual != expected:
            sys.exit(f"{label}: expected {expected}, got {actual}")

    git("init", "-q")
    markdown = "bench/README.md"
    interpreter = "src/interpreter/cells.vva"
    other_inputs = ["docs/language.md", "bench/data/note.md", "seed/velvalia.gz",
                    ".github/workflows/check.yml", "src/interpreter/scalar.vva",
                    "tests/fixtures/site/note.md", "examples/velvalia_com/content/search.txt",
                    "bench/not\nplain.md"]
    for path in [markdown, interpreter, *other_inputs]:
        write(path)
    base = commit()
    check("identical tree", base, base, "full")
    write(markdown)
    docs = commit()
    check("documentation", base, docs, "docs")
    check("multiple merge bases", f"{base}\n{docs}", docs, "full")
    check("earlier revision", docs, base, "full")
    write(interpreter)
    check("mixed branch across two commits", base, commit(), "full")

    git("reset", "--hard", base)
    write(interpreter)
    check("interpreter", base, commit(), "interpreter")

    for path in other_inputs:
        git("reset", "--hard", docs)
        write(path)
        check(path, base, commit(), "full")

    for content in (b"\0", b"\xff"):
        git("reset", "--hard", base)
        (root / markdown).write_bytes(content)
        check("non-text Markdown", base, commit(), "full")

    for operation in ("add", "delete", "rename", "symlink", "executable"):
        git("reset", "--hard", base)
        page = root / markdown
        if operation == "add":
            write("bench/new.md")
        elif operation == "delete":
            page.unlink()
        elif operation == "rename":
            page.rename(root / "bench/new.md")
        elif operation == "symlink":
            page.unlink()
            page.symlink_to("data/note.md")
        else:
            page.chmod(0o755)
        check(operation, base, commit(), "full")

print("ok CI change scope")
