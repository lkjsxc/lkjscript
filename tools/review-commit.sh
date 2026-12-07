#!/usr/bin/env bash
# Review the checked local meaning of the compiler at HEAD against a Git revision.
set -euo pipefail
cd "$(dirname "$0")/.."
if (( $# < 1 || $# > 3 )); then
    echo "usage: tools/review-commit.sh PARENT [COMPILER [ROW_LIMIT]]" >&2
    exit 2
fi
parent=$(git rev-parse --verify --end-of-options "$1^{commit}")
candidate=$(git rev-parse --verify HEAD^{commit})
compiler=$(realpath "${2:-target/lkjscript}")
limit=${3:-27}
if [[ ! $limit =~ ^[0-9]+$ ]]; then
    echo "ROW_LIMIT must be a nonnegative integer" >&2
    exit 2
fi
umask 077
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
mkdir "$work/parent" "$work/candidate"
# Export complete tracked compiler inputs. Both revisions use their own library,
# and neither can see the working tree's uncommitted compiler sources.
git archive "$parent" src library | tar -xf - -C "$work/parent"
git archive "$candidate" src library | tar -xf - -C "$work/candidate"
for side in parent candidate; do
    "$compiler" ir src/main.lkj --source-dir "$work/$side" \
        --library-dir "$work/$side/library" --no-store -o "$work/$side.lkjir"
done
"$compiler" certificate "$work/candidate.lkjir" --against "$work/parent.lkjir" \
    --limit "$limit" --format human --no-store
