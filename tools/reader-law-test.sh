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
    grep -E '"unit_transition_valid_states":'"$1"'[,}]' "$tmp/log" >/dev/null || { cat "$tmp/log"; exit 1; }
    "$tmp/image" >"$tmp/actual"
    cmp "$tmp/expected" "$tmp/actual"
}

sample() {
    accept "$4"
    grep -F "$3" "$tmp/log" >/dev/null || { cat "$tmp/log"; exit 1; }
    sed -n "s/.*\"unit_transition_replay_ms\":\([^,}]*\).*/reader replay $1 $2 \\1 ms/p" "$tmp/log"
}

# Each pair uses a fresh store, followed by the same authenticated unit bodies.
for layout in offset remaining; do
    cp "$fixtures/$layout.lkj" "$provider"
    for pair in 1 2 3; do
        store="$tmp/$layout-$pair"
        mkdir "$store"
        sample "$layout" "cold-$pair" 'checked=2 reused=0 emitted=2' 8
        cp "$tmp/image" "$tmp/previous"
        sample "$layout" "warm-$pair" 'checked=0 reused=2 emitted=0' 8
        cmp "$tmp/image" "$tmp/previous"
    done
    "$compiler" run whole.lkj --source-dir "$tmp/src" --engine interpreter >"$tmp/actual"
    cmp "$tmp/expected" "$tmp/actual"
done

# Switch provider with the same checked client and the same authenticated store.
store="$tmp/offset-1"
cp "$fixtures/offset.lkj" "$provider"
accept 8
identity=$(sed -n 's/^LKJSCRIPT_UNIT_DETAIL name=owner .* interface=\([0-9a-f]*\) .*/\1/p' "$tmp/log")
test "${#identity}" -eq 64
cp "$fixtures/remaining.lkj" "$provider"
accept 8
grep -F "interface=$identity" "$tmp/log" | grep -F 'name=owner disposition=checked'
grep -F 'name=client disposition=reused' "$tmp/log"
cp "$tmp/image" "$tmp/previous"

refuse() {
    if build >"$tmp/log" 2>&1; then echo "unexpected Reader publication ($1)" >&2; exit 1; fi
    grep -F "E_UNIT_LAW $1" "$tmp/log" >"$tmp/diagnostic" || { cat "$tmp/log"; exit 1; }
    if [ -n "${2:-}" ]; then
        grep -E "(^|/)$2: E_UNIT_LAW " "$tmp/diagnostic" || { cat "$tmp/log"; exit 1; }
    else
        cat "$tmp/diagnostic"
    fi
    cmp "$tmp/image" "$tmp/previous"
}

refuse_pair() {
    store="$tmp/refuse-$1"
    mkdir "$store"
    refuse "$2" "${3:-}"
    grep -F 'name=owner disposition=checked' "$tmp/log"
    grep -F 'name=client disposition=checked' "$tmp/log"
    refuse "$2" "${3:-}"
    grep -F 'name=owner disposition=reused' "$tmp/log"
    grep -F 'name=client disposition=reused' "$tmp/log"
}

offset="$fixtures/offset.lkj"
sed 's/i < bytes.len()/i <= bytes.len()/' "$offset" >"$provider"
refuse_pair read-past-end 'reader replay in owner::fixed: unproved input byte index' 'owner\.lkj:30:19'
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
sed 's/cursor: len - len/cursor: len/' "$offset" >"$provider"
refuse_pair nonzero-start 'reader constructor did not establish position zero'
sed 's/cursor: len - len/cursor: 1usize/' "$offset" >"$provider"
refuse_pair invalid-cursor 'reader cursor left its representation domain'
sed 's/{ reader.cursor }/{ if reader.cursor < 1 { reader.cursor } else { reader.data.len() - reader.cursor } }/' "$offset" >"$provider"
refuse_pair mixed-encoding 'reader abstraction changes its encoding across branches'
cp "$offset" "$provider"
printf '\npub fn rewind(reader: &mut Reader) { reader.cursor = 0; }\n' >>"$provider"
refuse_pair extra-export 'extra provider export owner::rewind'
cp "$offset" "$provider"
sed 's/(true, left, len)/(true, left, p)/' "$fixtures/client.lkj" >"$tmp/src/client.lkj"
refuse_pair invalid-model 'client emitted an invalid successful reader interval'
cp "$fixtures/client.lkj" "$tmp/src/client.lkj"
# A different Reader's cursor is outside the selected receiver's frame.
sed 's/    Reader { data, cursor: len - len }/    let mut reader = Reader { data, cursor: len };\n    reader.cursor = len - len;\n    reader/' "$offset" >"$provider"
refuse_pair outside-frame 'reader replay in owner::make: write outside the receiver cursor'

# Both exact projections still work when take's unused up-to mode is wrong.
# Use the for-loop provider to isolate role selection.
cp "$fixtures/client-bytes.lkj" "$tmp/src/client.lkj"
sed 's/else { len }/else { at }/' "$fixtures/remaining.lkj" >"$provider"
store="$tmp/bytes-only"
mkdir "$store"
sample bytes-only cold 'checked=2 reused=0 emitted=2' 4
cp "$tmp/image" "$tmp/previous"
sample bytes-only warm 'checked=0 reused=2 emitted=0' 4
cmp "$tmp/image" "$tmp/previous"
"$compiler" run whole.lkj --source-dir "$tmp/src" --engine interpreter >"$tmp/actual"
cmp "$tmp/expected" "$tmp/actual"
sed -i 's/Some(bytes\[0\])/Some(42u8)/' "$provider"
refuse_pair wrong-byte 'reader did not return the input octets' 'owner\.lkj:20:5'

# Moving byte behind an authenticated adapter must preserve the obligation.
cp "$tmp/src/units.lkj" "$tmp/original-units.lkj"
sed -e 's/"client=client.lkj"/"adapter=adapter.lkj", "client=client.lkj"/' \
    -e 's/"client=owner"/"adapter=owner", "client=owner", "client=adapter"/' \
    "$tmp/original-units.lkj" >"$tmp/src/units.lkj"
cat >"$tmp/src/adapter.lkj" <<'EOF'
use crate::owner::{self, Reader};

pub fn byte<'a>(reader: &mut Reader<'a>) -> Option<u8> { owner::byte(reader) }
EOF
sed -i 's/{byte, fixed, make};/{fixed, make};\nuse crate::adapter::byte;/' "$tmp/src/client.lkj"
store="$tmp/adapter"
mkdir "$store"
refuse 'reader did not return the input octets' 'owner\.lkj:20:5'
sed -i 's/Some(42u8)/Some(bytes[0])/' "$provider"
store="$tmp/adapter-pass"
mkdir "$store"
sample adapter cold 'checked=3 reused=0 emitted=3' 4
mv "$tmp/original-units.lkj" "$tmp/src/units.lkj"

cp "$fixtures/client.lkj" "$tmp/src/client.lkj"
cp "$fixtures/remaining.lkj" "$provider"
store="$tmp/remaining-1"
"$compiler" check-units units.lkj --source-dir "$tmp/src" --store "$store" --store-key "$key"
printf 'ok authored Reader cursor law, shared provider interface %s\n' "$identity"
