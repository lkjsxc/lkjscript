#!/usr/bin/env bash
# Matched, same-host authored-file parsing comparison on the compiler root.
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/.."
if (($# != 2 && $# != 3)); then
    printf 'usage: %s BASELINE CANDIDATE [SOURCE_REVISION]\n' "$0" >&2
    exit 2
fi
baseline=$(realpath "$1")
candidate=$(realpath "$2")
revision=$(git rev-parse --verify "${3:-HEAD}^{commit}")
unset LKJSCRIPT_STORE LKJSCRIPT_STORE_KEY
umask 077
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
trap 'exit 130' INT
trap 'exit 143' HUP TERM
mkdir "$work/source" "$work/A" "$work/B"
git archive "$revision" src library | tar -x -C "$work/source"
cp "$baseline" "$work/baseline"
cp "$candidate" "$work/candidate"
head -c 32 /dev/urandom > "$work/key"
cd "$work/source"
cp src/driver.lkj "$work/base"
for n in {1..6}; do
    OLD='\"route\":\"compiler\"' NEW="\\\"route\\\":\\\"parse00$n\\\"" awk '
    at=index($0, ENVIRON["OLD"]) {
        n++
        $0=substr($0, 1, at-1) ENVIRON["NEW"] substr($0, at+length(ENVIRON["OLD"]))
    }
    { print }
    END { if (n != 1) exit 1 }
' "$work/base" > "$work/edit$n"
done
printf '# source=%s baseline=%s candidate=%s started_utc=%s\n' "$revision" \
    "$(sha256sum "$work/baseline" | cut -d' ' -f1)" "$(sha256sum "$work/candidate" | cut -d' ' -f1)" "$(date -u +%FT%TZ)"
printf '%s\n' $'label\tproducer\tvariant\twall_s\tpeak_rss_KiB\tload_before_1_5_15\tload_after_1_5_15\tload_parse_ms\tkey_hash_ms\tfront_restore_ms\tparsed_files\treused_files\tfrontend_definitions\tIR_bodies_checked\tIR_proofs_reused'
sample() {
    local label=$1 role=$2 variant=$3 exe before after wall rss
    if [[ $role == A ]]; then exe=$work/baseline; else exe=$work/candidate; fi
    cp "$work/$variant" src/driver.lkj
    before=$(cut -d' ' -f1-3 /proc/loadavg)
    if ! /usr/bin/time -f '%e %M' -o "$work/$label.time" \
        timeout --kill-after=10s 900s "$exe" check src/main.lkj --library-dir library \
        --store "$work/$role" --store-key "$work/key" --store-bytes 2147483648 --stats \
        > "$work/$label.out" 2> "$work/$label.err"; then
        cat "$work/$label.err" >&2
        exit 1
    fi
    after=$(cut -d' ' -f1-3 /proc/loadavg)
    read -r wall rss < "$work/$label.time"
    sed -n 's/^LKJSCRIPT_STATS //p' "$work/$label.err" | jq -er \
        --arg label "$label" --arg role "$role" --arg variant "$variant" \
        --arg wall "$wall" --arg rss "$rss" --arg before "$before" --arg after "$after" '
        [$label, $role, $variant, $wall, $rss, $before, $after,
         .load_parse_ms, .key_hash_ms, (.front_restore_ms // "-"),
         (.parse_files_parsed // "-"), (.parse_files_reused // "-"),
         .front_definitions, (.ir_functions - .checked_reused), .checked_reused] | @tsv'
    if [[ $label =~ ^pair ]]; then
        sed -n 's/^LKJSCRIPT_STATS //p' "$work/$label.err" | jq -e '
            .front_definitions == 1 and .ir_functions - .checked_reused == 1' >/dev/null
        if [[ $role == B ]]; then
            sed -n 's/^LKJSCRIPT_STATS //p' "$work/$label.err" | jq -e '
                .parse_files_parsed == 1 and .parse_files_reused > 0' >/dev/null
        fi
    fi
}
sample cold-A A base
sample cold-B B base
sample unchanged-A A base
sample unchanged-B B base
sample pair-1-A A edit1
sample pair-1-B B edit1
sample pair-2-B B edit2
sample pair-2-A A edit2
sample pair-3-B B edit3
sample pair-3-A A edit3
sample pair-4-A A edit4
sample pair-4-B B edit4
sample pair-5-A A edit5
sample pair-5-B B edit5
sample pair-6-B B edit6
sample pair-6-A A edit6
