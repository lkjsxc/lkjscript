#!/usr/bin/env python3
"""Mark each selected library struct in isolation and count the first refusal."""
import argparse
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
import os
from pathlib import Path
import re
import shutil
import subprocess

DECLARATION = re.compile(
    r"^(?:pub(?:\([^)]*\))? )?(?P<mark>struct) (?P<name>\w+)"
    r"(?P<header>[^;{(]*)(?P<start>[;{(])",
    re.M,
)
FIELD = re.compile(r"(?:^|,)\s*(?P<visibility>pub(?:\([^)]*\))?\s+)?\w+:")
PACKAGE_REASONS = ("sealed type family requires", "sealed family requires")
MEMBERSHIP_REASON = "only the defining unit may access a sealed representation"


def inventory(library):
    authored = 0
    for path in sorted(library.glob("*.lkj")):
        text = path.read_text()
        # Preserve source offsets used to insert the modifier.
        code = re.sub(r"//[^\n]*", lambda match: " " * len(match[0]), text)
        for declaration in DECLARATION.finditer(code):
            authored += 1
            if declaration["start"] == ";":
                continue
            if declaration["start"] != "{":
                raise SystemExit(f"unexpected tuple struct {path}:{declaration['name']}")
            fields = code[declaration.end():code.index("}", declaration.end())]
            if not any(field["visibility"] is None for field in FIELD.finditer(fields)):
                continue
            header = declaration["header"].strip().removeprefix("<").removesuffix(">")
            generic = any(part.strip() and not part.strip().startswith("'")
                          for part in header.split(","))
            yield path.name, declaration["name"], declaration.start("mark"), generic
    if authored != 120:
        raise SystemExit(f"expected 120 library structs, found {authored}")


def classify(log, status):
    if status == 0:
        return "admitted"
    first = next((line for line in log.splitlines()
                  if re.search(r": E_[A-Z_]+ ", line) and ": E_BLOCKED " not in line), "")
    if ": E_SEAL " not in first:
        return "other"
    if any(reason in first for reason in PACKAGE_REASONS):
        return "package-header"
    if MEMBERSHIP_REASON in first:
        return "membership"
    return "other"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("compiler", type=lambda name: Path(name).resolve())
    parser.add_argument("output", type=lambda name: Path(name).resolve())
    args = parser.parse_args()
    library = Path(__file__).resolve().parents[2] / "library"
    subjects = list(inventory(library))
    print("inventory", len(subjects), Counter(generic for *_, generic in subjects), flush=True)
    if Counter(generic for *_, generic in subjects) != {False: 41, True: 59}:
        raise SystemExit("survey inventory changed")
    args.output.mkdir()

    def run(subject):
        file, name, mark, generic = subject
        trial = args.output / f"{file}-{name}"
        trial.mkdir()
        copied = trial / "library"
        shutil.copytree(library, copied)
        path = copied / file
        source = path.read_text()
        path.write_text(source[:mark] + "sealed " + source[mark:])
        outcome = subprocess.run(
            [args.compiler, "check-library", "--no-store", "--library-dir", copied],
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
        )
        (trial / "check.log").write_text(outcome.stdout)
        shutil.rmtree(copied)
        return file, name, "generic" if generic else "ordinary", classify(outcome.stdout, outcome.returncode)
    jobs = int(os.getenv("LKJSCRIPT_GATE_JOBS", "4"))
    with ThreadPoolExecutor(max_workers=jobs) as workers:
        results = list(workers.map(run, subjects))
    with (args.output / "verdicts.tsv").open("w") as rows:
        for row in results:
            rows.write("\t".join(row) + "\n")
    for key, value in sorted(Counter(row[2:] for row in results).items()):
        print(*key, value, flush=True)
    if any(row[-1] == "other" for row in results):
        raise SystemExit("unclassified failures in verdicts.tsv")


if __name__ == "__main__":
    main()
