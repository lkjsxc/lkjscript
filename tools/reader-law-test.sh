#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
compiler=${1:-target/lkjscript}
fixtures=formal/examples/import-law/reader
mkdir -p target
tmp=$(mktemp -d "$PWD/target/reader-law.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/src"
key=$(XDG_STATE_HOME="$tmp/state" sh tools/store-key.sh)
cp "$fixtures/client.lkj" "$fixtures/units.lkj" "$fixtures/whole.lkj" "$tmp/src/"
provider="$tmp/src/owner.lkj"
printf '42\n' >"$tmp/expected"

build() {
    "$compiler" build-units units.lkj --source-dir "$tmp/src" --store "$store" \
        --store-key "$key" --grant out -o "$tmp/image" --stats
}

accept() {
    build >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
    grep -F '"unit_transition_valid_states":8' "$tmp/log" >/dev/null || { cat "$tmp/log"; exit 1; }
    "$tmp/image" >"$tmp/actual"
    cmp "$tmp/expected" "$tmp/actual"
}

sample() {
    accept
    grep -F "$3" "$tmp/log" >/dev/null || { cat "$tmp/log"; exit 1; }
    sed -n "s/.*\"unit_transition_replay_ms\":\([^,}]*\).*/reader replay $1 $2 \\1 ms/p" "$tmp/log"
}

# Each pair uses a fresh store, followed by the same authenticated unit bodies.
for layout in offset remaining; do
    cp "$fixtures/$layout.lkj" "$provider"
    for pair in 1 2 3; do
        store="$tmp/$layout-$pair"
        mkdir "$store"
        sample "$layout" "cold-$pair" 'checked=2 reused=0 emitted=2'
        cp "$tmp/image" "$tmp/previous"
        sample "$layout" "warm-$pair" 'checked=0 reused=2 emitted=0'
        cmp "$tmp/image" "$tmp/previous"
    done
    "$compiler" run whole.lkj --source-dir "$tmp/src" --engine interpreter >"$tmp/actual"
    cmp "$tmp/expected" "$tmp/actual"
done

# Switch provider with the same checked client and the same authenticated store.
store="$tmp/offset-1"
cp "$fixtures/offset.lkj" "$provider"
accept
identity=$(sed -n 's/^LKJSCRIPT_UNIT_DETAIL name=owner .* interface=\([0-9a-f]*\) .*/\1/p' "$tmp/log")
test "${#identity}" -eq 64
cp "$fixtures/remaining.lkj" "$provider"
accept
grep -F "interface=$identity" "$tmp/log" | grep -F 'name=owner disposition=checked'
grep -F 'name=client disposition=reused' "$tmp/log"
cp "$tmp/image" "$tmp/previous"

refuse() {
    if build >"$tmp/log" 2>&1; then echo "unexpected Reader publication ($1)" >&2; exit 1; fi
    grep -F "E_UNIT_LAW $1" "$tmp/log" || { cat "$tmp/log"; exit 1; }
    cmp "$tmp/image" "$tmp/previous"
}

refuse_pair() {
    store="$tmp/refuse-$1"
    mkdir "$store"
    refuse "$2"
    grep -F 'name=owner disposition=checked' "$tmp/log"
    grep -F 'name=client disposition=checked' "$tmp/log"
    refuse "$2"
    grep -F 'name=owner disposition=reused' "$tmp/log"
    grep -F 'name=client disposition=reused' "$tmp/log"
}

offset="$fixtures/offset.lkj"
sed 's/else if exact { return None; }/else if exact { reader.cursor = len; return None; }/' "$offset" >"$provider"
refuse_pair consume-on-failure 'reader cursor differs'
sed '/let bytes = take(reader, 8, true)?;/,$d' "$offset" >"$provider"
printf '    let _ = take(reader, 8, true);\n    None\n}\n' >>"$provider"
refuse_pair always-short 'reader success or failure differs'
sed 's/{ at + n }/{ if exact { at + n } else { at } }/' "$offset" >"$provider"
refuse_pair short-up-to 'reader cursor differs'
sed '/Some(\&reader.data\[at\.\.end\])/i\    if n <= 0usize { return Some(\&reader.data[0..0]); }' "$offset" >"$provider"
refuse_pair empty-origin 'reader returned different input endpoints'
sed 's/(8 \* i)/(8 * (7 - i))/' "$offset" >"$provider"
refuse_pair reversed-word 'reader returned a different input octet or bit position'
cp "$fixtures/remaining.lkj" "$provider"
store="$tmp/remaining-1"
"$compiler" check-units units.lkj --source-dir "$tmp/src" --store "$store" --store-key "$key"
printf 'ok authored Reader cursor law, shared provider interface %s\n' "$identity"
