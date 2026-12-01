#!/usr/bin/env bash
# Whole-source and explicit-unit checking measurements, outside the gate.
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/.."
if (($# > 2)); then
    printf 'usage: %s [COMPILER [SOURCE_REVISION]]\n' "$0" >&2
    exit 2
fi
compiler=$(realpath -- "${1:-target/lkjscript}")
revision=$(git rev-parse --verify "${2:-HEAD}^{commit}")
[[ -x $compiler ]]
unset LKJSCRIPT_STORE LKJSCRIPT_STORE_KEY
umask 077
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
trap 'exit 130' INT
trap 'exit 143' HUP TERM
mkdir "$work/source"
git archive "$revision" src library examples/document_tree | tar -x -C "$work/source"
cp -- "$compiler" "$work/producer"
compiler=$work/producer
head -c 32 /dev/urandom > "$work/key"
cd "$work/source"
library=(--library-dir library)
runtime=(--runtime-source library/runtime.lkj)
# Accommodate both compiler semantic snapshots and their transient cache writes.
store_options=(--store-key "$work/key" --store-bytes 2147483648)
printf '# source=%s compiler_sha256=%s started_utc=%s\n' \
    "$revision" "$(sha256sum "$compiler" | cut -d' ' -f1)" "$(date -u +%FT%TZ)"

fail() { printf 'compiler-warm-check: %s\n' "$*" >&2; exit 1; }

status_is() {
    local label=$1 expected=$2 status=0
    shift 2
    "$@" > "$work/$label.out" 2> "$work/$label.err" || status=$?
    if [[ $status != "$expected" ]]; then
        cat "$work/$label.out" "$work/$label.err" >&2
        fail "$label exited $status, expected $expected"
    fi
}

require_authority_refusal() {
    local label=$1 owner=$2
    [[ ! -s $work/$label.out ]] || fail "$label produced output on refusal"
    grep -F 'E_AUTHORITY function '"$owner"' exceeds declared authority: stdout_write;' \
        "$work/$label.err" | grep -Fq 'dynamic slot lay_out contract' \
        || { cat "$work/$label.err" >&2; fail "$label lost the widened slot refusal"; }
}

replace_once() {
    OLD=$1 NEW=$2 awk '
        at = index($0, ENVIRON["OLD"]) {
            count++
            $0 = substr($0, 1, at-1) ENVIRON["NEW"] substr($0, at+length(ENVIRON["OLD"]))
        }
        { print }
        END { if (count != 1) exit 1 }
    ' "$3" > "$4" || fail "edit anchor must occur once in $3"
}

document=examples/document_tree/main.lkj
cp "$document" "$work/document.base"
replace_once 'page.line(depth, "# ", self.title.as_str());' \
    'page.line(depth, "> ", self.title.as_str());' "$document" "$work/document.body"
awk '
    /^trait Component \{$/ {
        print
        if (getline != 1 || $0 != "    #[authority()]") exit 1
        print "    #[authority(stdout_write)]"
        count++
        next
    }
    { print }
    END { if (count != 1) exit 1 }
' "$document" > "$work/document.contract"

mkdir split
cat > split/units.lkj <<'SOURCE'
const UNITS: &[&str] = &["revision=revision.lkj", "app=app.lkj"];
const DEPENDS: &[&str] = &["app=revision"];
const ENTRY: &str = "app::main";
SOURCE
sed -n '/^#\[authority(stdout_write)\]$/,/^}$/p' "$document" |
    sed 's/let report = revise();/let report = crate::revision::revise();/' > split/app.lkj
for variant in base body contract; do
    sed -e 's/^fn revise()/pub fn revise()/' -e '/^#\[authority(stdout_write)\]$/,/^}$/d' \
        "$work/document.$variant" > "$work/revision.$variant"
done
unit_args=(units.lkj --source-dir split "${library[@]}")

cp src/driver.lkj "$work/driver.base"
replace_once '\"route\":\"compiler\"' '\"route\":\"frontend\"' \
    src/driver.lkj "$work/driver.body"
cat > "$work/generic.base" <<'SOURCE'
struct Counter { value: i64 }
impl Counter {
    fn count<T>(&self, _marker: T) -> i64 { self.value + 1 }
}
pub fn probe() -> i64 { Counter { value: 40 }.count(()) }
SOURCE
replace_once 'self.value + 1' 'self.value + 2' "$work/generic.base" "$work/generic.body"

measure() {
    local route=$1 phase=$2 store=$3 expected=$4 command=$5
    shift 5
    local label=$route-$phase before after wall rss stats
    before=$(cut -d' ' -f1-3 /proc/loadavg)
    status_is "$label" "$expected" /usr/bin/time -f '%e %M' -o "$work/$label.time" \
        timeout --kill-after=10s 900s "$compiler" "$command" "$@" "${library[@]}" \
        --store "$store" "${store_options[@]}" --stats
    after=$(cut -d' ' -f1-3 /proc/loadavg)
    read -r wall rss < <(tail -n 1 "$work/$label.time")
    stats=$(sed -n 's/^LKJSCRIPT_STATS //p' "$work/$label.err")
    [[ -n $stats && $rss =~ ^[0-9]+$ ]] || fail "$label missing measurements"
    jq -er --arg route "$route" --arg phase "$phase" --arg wall "$wall" --arg rss "$rss" \
        --arg before "$before" --arg after "$after" --argjson exit "$expected" '
        (.ir_functions // (if $route == "document" and $exit == 1 then .front_functions else null end)) as $functions |
        (if $route == "document-units" then ((.unit_load_ms // 0) + (.unit_elaborate_ms // 0))
         else ((.load_parse_ms // 0) + (.resolve_ms // 0) + (.type_ms // 0) + (.build_ir_ms // 0)) end) as $frontend |
        [$route, $phase, $exit, $wall, $rss, $before, $after,
         (if $route == "document-units" then "-" else .front_definitions end),
         (if $functions then ($functions - .checked_reused) else "-" end),
         (if $functions then .checked_reused else "-" end),
         (.units_checked // "-"), (.units_reused // "-"), (.producer_hash_ms // 0),
         ($frontend * 1000 | round / 1000),
         (.check_body_ms // .unit_check_ms // "-")] | @tsv
    ' <<< "$stats"
}

measure_edits() {
    local route=$1 input=$2 variants=$3 command=$4
    shift 4
    local warmed="$work/$route-base" store_body="$work/$route-body" store_contract="$work/$route-contract"
    mkdir "$warmed" "$store_body"
    cp "$variants.base" "$input"
    measure "$route" base-cold "$warmed" 0 "$command" "$@"
    measure "$route" base-warm "$warmed" 0 "$command" "$@"
    cp "$variants.body" "$input"
    measure "$route" body-warm "$warmed" 0 "$command" "$@"
    measure "$route" body-cold "$store_body" 0 "$command" "$@"
    if [[ -f $variants.contract ]]; then
        mkdir "$store_contract"
        cp "$variants.contract" "$input"
        measure "$route" contract-warm "$warmed" 1 "$command" "$@"
        measure "$route" contract-cold "$store_contract" 1 "$command" "$@"
        local owner=revise
        if [[ $route == document-units ]]; then owner=revision::revise; fi
        require_authority_refusal "$route-contract-warm" "$owner"
        require_authority_refusal "$route-contract-cold" "$owner"
    fi
    cp "$variants.base" "$input"
}

printf '%s\n' $'route\tphase\texit\twall_s\tpeak_rss_KiB\tload_before_1_5_15\tload_after_1_5_15\tfrontend_definitions\tIR_bodies_checked\tIR_body_proofs_reused\tunits_checked\tunits_reused\tproducer_hash_ms\tfrontend_ms\tchecker_ms'
measure_edits document "$document" "$work/document" check "$document"
measure_edits document-units split/revision.lkj "$work/revision" check-units units.lkj --source-dir split
measure_edits compiler src/driver.lkj "$work/driver" check src/main.lkj
measure_edits generic generic.lkj "$work/generic" check generic.lkj

for row in 'base-cold 2 0' 'base-warm 0 2' 'body-warm 1 1' 'body-cold 2 0'; do
    read -r phase checked reused <<< "$row"
    grep -Fxq "LKJSCRIPT_UNITS checked=$checked reused=$reused emitted=0 total=2" \
        "$work/document-units-$phase.out" || fail "unexpected unit selection in $phase"
done
printf '# units body-warm checked=revision reused=app; contract refused in revision before app\n'

export_ir() {
    local label=$1 input=$2
    shift 2
    status_is "$label-ir" 0 timeout --kill-after=10s 900s "$compiler" ir "$input" \
        "${library[@]}" --stats -o "$work/$label.lkjir" "$@"
}

fresh_definitions() {
    sed -n 's/^LKJSCRIPT_STATS //p' "$work/$1.err" | jq -er '.front_definitions'
}

export_variant() {
    local route=$1 variant=$2 input=$3 label=$1-$2 store=$work/$1-ir-store
    if [[ $variant == base ]]; then mkdir "$store"; fi
    export_ir "$label" "$input" --store "$store" "${store_options[@]}"
    if [[ $variant == body ]]; then
        export_ir "$label-cold" "$input" --no-store
        cmp "$work/$label.lkjir" "$work/$label-cold.lkjir" || fail "$route warm and cold IR differ"
        [[ $(fresh_definitions "$label-ir") == "$(fresh_definitions "$label-warm")" ]] ||
            fail "$route warm IR export and check took different frontend routes"
        printf '# %s warm and cold body IR are byte-identical (%s fresh definitions)\n' \
            "$route" "$(fresh_definitions "$label-ir")"
    fi
}

one_changed_body() {
    local route=$1 pattern=$2 inventory count fresh header phase
    inventory=$(awk -v pattern="$pattern" -v edited="$work/$route-body.lkjir" '
        {
            if ((getline updated < edited) != 1) { invalid = 1; exit }
            if (/^fn /) { owner = $0; count++ }
            if ($0 == updated) next
            if ($0 !~ /^@/ || updated !~ /^@/ || owner !~ pattern || (target && target != owner)) {
                invalid = 1
                exit
            }
            target = owner
        }
        END {
            if (invalid || !target || (getline extra < edited) != 0) exit 1
            printf "%d\t%s\n", count, target
        }
    ' "$work/$route-base.lkjir") || fail "$route IR delta extends outside one edited implementation body"
    IFS=$'\t' read -r count header <<< "$inventory"
    for phase in base-cold base-warm body-warm body-cold; do
        case $phase in
            base-warm) fresh=0 ;;
            body-warm) fresh=1 ;;
            *) fresh=$count ;;
        esac
        sed -n 's/^LKJSCRIPT_STATS //p' "$work/$route-$phase.err" |
            jq -e --argjson count "$count" --argjson fresh "$fresh" \
                '.ir_functions == $count and .checked_reused == ($count - $fresh)' > /dev/null \
            || fail "$route $phase IR proof count differs from the body inventory"
    done
    printf '# %s body-warm rechecked %s of %s IR bodies\n' "$route" "$header" "$count"
}

index() {
    local label=$1 input=$2
    shift 2
    status_is "$label-index" 0 timeout --kill-after=10s 900s "$compiler" build "$input" \
        "${library[@]}" "${runtime[@]}" "${store_options[@]}" --store "$work/index" --index \
        -o "$work/$label.exe" "$@"
    snapshot=$(awk '/^LKJSCRIPT_SNAPSHOT / { print $2 }' "$work/$label-index.out")
    [[ $snapshot =~ ^[0-9a-f]{64}$ ]] || fail "$label missing snapshot"
}

fact() {
    local label=$1 input=$2 id=$3
    status_is "$label-$id-query" 0 "$compiler" query "$input" "${library[@]}" \
        "${store_options[@]}" --store "$work/index" --snapshot "$snapshot" --kind authority --id "$id"
    grep 'level=checked-ir.*fact=authority' "$work/$label-$id-query.out" > "$work/$label-$id.fact" \
        || fail "$label missing checked caller authority for $id"
    grep -Fq $'fact=continuation\tcursor=none' "$work/$label-$id-query.out" \
        || fail "$label did not return the complete authority answer for $id"
}

compare_facts() {
    local route=$1 id
    shift
    for id in "$@"; do
        cmp "$work/$route-base-$id.fact" "$work/$route-body-$id.fact" || fail "$route caller authority changed for $id"
    done
    printf '# %s byte-identical checked caller authority facts for %s\n' "$route" "$*"
}

mkdir "$work/index" "$work/unit-build"
sed 's/^\( *\)# /\1> /' examples/document_tree/expected.txt > "$work/document-body.expected"
for variant in base body; do
    cp "$work/document.$variant" "$document"
    cp "$work/revision.$variant" split/revision.lkj
    export_variant document "$variant" "$document"
    index "document-$variant" "$document" --grant output
    fact "document-$variant" "$document" revise
    fact "document-$variant" "$document" main
    expected=examples/document_tree/expected.txt
    if [[ $variant == body ]]; then expected=$work/document-body.expected; fi
    for engine in native interpreter; do
        label=document-$variant-$engine
        status_is "$label" 0 "$compiler" run examples/document_tree "${library[@]}" \
            "${runtime[@]}" --engine "$engine" --no-store
        cmp "$expected" "$work/$label.out"
        [[ ! -s $work/$label.err ]]
    done
    status_is "document-$variant-linked" 0 "$compiler" build-units "${unit_args[@]}" \
        "${runtime[@]}" --store "$work/unit-build" "${store_options[@]}" --grant output -o "$work/linked.exe"
    status_is "document-$variant-exec" 0 "$work/linked.exe"
    cmp "$expected" "$work/document-$variant-exec.out"
    [[ ! -s $work/document-$variant-exec.err ]]
done
one_changed_body document '^fn "lay_out[$]f[0-9]+<'
compare_facts document revise main
grep -Fq 'reachable-effects="" declared-bound="" ownership-cleanup=included' "$work/document-base-revise.fact"
grep -Fq 'reachable-effects="stdout_write" declared-bound="stdout_write" ownership-cleanup=included' \
    "$work/document-base-main.fact"
cp "$work/document.contract" "$document"
cp "$work/revision.contract" split/revision.lkj
for engine in native interpreter; do
    label=document-contract-$engine
    status_is "$label" 1 "$compiler" run examples/document_tree "${library[@]}" \
        "${runtime[@]}" --engine "$engine" --no-store
    require_authority_refusal "$label" revise
done
status_is document-contract-index 1 "$compiler" build "$document" "${library[@]}" "${runtime[@]}" \
    "${store_options[@]}" --store "$work/index" --index --grant output -o "$work/refused.exe"
require_authority_refusal document-contract-index revise
[[ ! -e $work/refused.exe ]]
status_is document-contract-linked 1 "$compiler" build-units "${unit_args[@]}" "${runtime[@]}" \
    --store "$work/unit-build" "${store_options[@]}" --grant output -o "$work/refused.exe"
require_authority_refusal document-contract-linked revision::revise
[[ ! -e $work/refused.exe ]]
printf '# document exact output on both engines and linked units; widened ceiling refused on all routes\n'

for variant in base body; do
    label=compiler-$variant
    cp "$work/driver.$variant" src/driver.lkj
    export_variant compiler "$variant" src/main.lkj
    index "$label" src/main.lkj
    fact "$label" src/main.lkj driver::main
    fact "$label" src/main.lkj main
    status_is "$label-native" 0 "$work/$label.exe" --help --stats --no-store
    status_is "$label-interpreter" 0 timeout --kill-after=10s 900s "$compiler" run "$work/$label.lkjir" \
        --engine interpreter --no-store -- --help --stats --no-store
    cmp "$work/$label-native.out" "$work/$label-interpreter.out"
    grep -q '^lkjscript check|build|' "$work/$label-native.out"
    stats_route=compiler
    if [[ $variant == body ]]; then stats_route=frontend; fi
    for engine in native interpreter; do
        sed -n 's/^LKJSCRIPT_STATS //p' "$work/$label-$engine.err" |
            jq -e --arg route "$stats_route" '.route == $route and .stopped_stage == "done"' > /dev/null \
            || fail "$label $engine did not observe the edited implementation"
    done
done
cmp "$work/compiler-base-native.out" "$work/compiler-body-native.out"
one_changed_body compiler '^fn "driver::finish[$]f[0-9]+<'
compare_facts compiler driver::main main
printf '# compiler help bytes and edited stats route verified on both engines\n'

for variant in base body; do
    cp "$work/generic.$variant" generic.lkj
    export_variant generic "$variant" generic.lkj
done
one_changed_body generic '^fn "count[$]f[0-9]+<'
for label in generic-body-warm generic-body-ir; do
    sed -n 's/^LKJSCRIPT_STATS //p' "$work/$label.err" |
        jq -e '.front_reused == 0 and .front_definitions > 1 and has("front_miss_ms")' > /dev/null ||
        fail "$label did not fall back to full elaboration"
done
printf '# generic method edit fell back to full elaboration\n'
