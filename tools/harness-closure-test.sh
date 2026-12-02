#!/bin/sh
# A dependency-only mutation exercises the actual fast inventory and staging
# paths without running any compiler or changing the checked-in source tree.
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
trap 'exit 130' INT
trap 'exit 143' HUP TERM
mkdir -p "$work/tools" "$work/src/check" "$work/src/leaf" "$work/fixtures" "$work/copied"
cp tools/harness-closure.sh tools/harness-closure.awk "$work/tools/"
cd "$work"
cat >src/main.lkj <<'SOURCE'
pub mod check; pub mod interpreter; pub mod dependency; pub mod leaf;
pub mod decoy;
SOURCE
cat >src/check.lkj <<'SOURCE'
mod nested;
use crate /* comment /* nested */ */ ::
    {dependency as d};
const TEXT: &str = "crate::decoy; mod decoy;";
const RAW: &str = r##"
mod decoy;
crate::decoy
"##;
SOURCE
cat >src/check/nested.lkj <<'SOURCE'
use super::super::{leaf};
SOURCE
printf '%s\n' 'use crate::leaf;' >src/dependency.lkj
printf '%s\n' 'mod value;' >src/leaf/mod.lkj
printf '%s\n' 'pub fn answer() -> usize { 42usize }' >src/leaf/value.lkj
printf '%s\n' 'pub fn answer() -> usize { 0usize }' >src/decoy.lkj
printf '%s\n' 'pub fn run() {}' >src/interpreter.lkj
printf '%s\n' 'mod check; fn main() {}' >src/checker_first.lkj
printf '%s\n' 'mod check; mod interpreter; fn main() {}' >src/checker_second.lkj
printf '%s\n' 'mod interpreter; fn main() {}' >src/model_only.lkj
printf '%s\n' 'mod check; mod local; fn main() {}' >fixtures/main.lkj
printf '%s\n' 'pub fn local() {}' >fixtures/local.lkj

status=0
sh tools/harness-closure.sh >out 2>error || status=$?
[ "$status" -eq 1 ]
for root in checker_first checker_second; do
    grep -Fq "src/$root.lkj: missing compiler module dependency" error
    grep -Fq "src/$root.lkj: missing compiler module leaf" error
done
if grep -Eq 'model_only|decoy' error; then cat error >&2; exit 1; fi
sh tools/harness-closure.sh fixtures/main.lkj copied
for module in dependency leaf; do grep -Fxq "mod $module;" copied/main.lkj; done
for module in check.lkj check/nested.lkj dependency.lkj leaf/mod.lkj leaf/value.lkj; do
    cmp "src/$module" "copied/$module"
done
cmp fixtures/local.lkj copied/local.lkj
[ ! -e copied/decoy.lkj ]
[ ! -e copied/interpreter.lkj ]
for root in checker_first checker_second; do
    printf '%s\n' 'mod dependency; mod leaf;' >>"src/$root.lkj"
done
sh tools/harness-closure.sh
printf '%s\n' 'ok harness closure: direct roots, grouped/relative imports, transitive copies, literal/comment exclusion'
