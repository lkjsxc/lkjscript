#!/usr/bin/env bash
# Measurements staged from the current production source.
# Stdout is one TSV record consumed by beyond-census.sh.
set -euo pipefail

method=$1 compiler=$2 repo=$3 fixture=$4 work=$5
library=$repo/library
mkdir -p "$work"

residual_count() {
    local source=$1 entry=$2 report=$3
    "$compiler" residual "$source" --entry "$entry" --library-dir "$library" --no-store -o "$report"
    awk -F '\t' -v entry="$entry" '
        NR == 1 && $0 == ("residual entry \"" entry "\"") { selected = 1 }
        $1 == "function" && $3 == ("\"" entry "\"") { roots++ }
        $1 == "site" && $5 == "residual" { count++ }
        END { if (!selected || roots != 1) exit 1; print count + 0 }
    ' "$report"
}

total_on_untrusted_input() {
    cp "$repo/src/ir.lkj" "$repo/src/ir_binary.lkj" "$work"
    printf 'mod ir;\nmod ir_binary;\n' > "$work/main.lkj"
    local decoder parser
    decoder=$(residual_count "$work/main.lkj" ir_binary::read "$work/decoder.residual")
    parser=$(residual_count "$library/http_protocol.lkj" parse_with_methods "$work/parser.residual")
    printf 'checked-report\tallocation-and-stack-excluded\tread=%s,parse_with_methods=%s\n' "$decoder" "$parser"
}

run_frame_entry() {
    local ir=$1 engine=$2 image=$3
    local entry=(--entry http_server::frame_probe --no-store --grant "root=$work/root" --grant out)
    if [[ $engine == native ]]; then
        "$compiler" build "$ir" "${entry[@]}" --no-opt -o "$image" && "$image"
    else
        "$compiler" run "$ir" "${entry[@]}" --engine interpreter
    fi
}

run_framed_entry() {
    local stem=$1 engine=$2 ir=$work/$1.lkjir
    "$work/verify-frame" < "$ir" > "$work/$stem.$engine.frame" || return
    run_frame_entry "$ir" "$engine" "$work/$stem.native"
}

write_frame() {
    local stem engine result status line expected
    mkdir -p "$work/right" "$work/twin" "$work/root" "$work/verifier"
    touch "$work/root/file"
    cp "$library/http_protocol.lkj" "$library/http_policy.lkj" "$work/right"
    printf 'mod http_protocol;\nmod http_policy;\nmod http_server;\n' > "$work/right/main.lkj"
    cat "$library/http_server.lkj" "$fixture/probe.lkj" > "$work/right/http_server.lkj"
    cp -R "$work/right/." "$work/twin/"
    cat "$library/http_server.lkj" > "$work/twin/http_server.lkj"
    sed -f "$fixture/write-restore.sed" "$fixture/probe.lkj" >> "$work/twin/http_server.lkj"
    for stem in right twin; do
        "$compiler" ir "$work/$stem/main.lkj" --library-dir "$library" --no-store -o "$work/$stem.lkjir"
    done
    sh "$repo/tools/harness-closure.sh" "$fixture/verify.lkj" "$work/verifier"
    "$compiler" build "$work/verifier/main.lkj" --no-store --no-opt \
        --grant input --grant output --grant errors --grant status -o "$work/verify-frame"

    line=$(awk '/^    forward_clamp\(&mut connection\);$/ { print NR; exit }' "$work/twin/http_server.lkj")
    [[ -n $line ]] || return 1
    expected="$work/twin/http_server.lkj:$line:5: E_OBLIGATION call may write outside its declared frame"
    for engine in native interpreter; do
        result=$(run_framed_entry right "$engine")
        [[ $result == true ]] || { printf 'write-frame right %s: %s\n' "$engine" "$result" >&2; return 1; }
        status=0
        run_framed_entry twin "$engine" > "$work/twin.$engine.out" 2> "$work/twin.$engine.err" || status=$?
        if [[ $status != 1 || $(cat "$work/twin.$engine.err") != "$expected" ||
            -s $work/twin.$engine.out || -e $work/twin.native ]]; then
            printf 'write-frame twin %s: expected %s\n' "$engine" "$expected" >&2
            cat "$work/twin.$engine.err" >&2
            return 1
        fi

        # The ordinary entry check admits the twin and it observes the same values.
        result=$(run_frame_entry "$work/twin.lkjir" "$engine" "$work/unframed-twin.native")
        [[ $result == true ]] || { printf 'write-frame unframed twin %s: %s\n' "$engine" "$result" >&2; return 1; }
    done
    cmp "$work/right.native.frame" "$work/right.interpreter.frame"
    sha256sum "$work/right.lkjir" "$work/right.native" "$work/twin.lkjir" "$work/verify-frame" > "$work/frame.sha256"
    printf 'native+interpreter\twrite-restore=refused:E_OBLIGATION\t0\t1/1\n'
}

http_rejection() {
    local engine native result
    for engine in native interpreter; do
        result=$("$compiler" run "$fixture/probe.lkj" --library-dir "$library" --no-store \
            --engine "$engine" --grant out)
        if [[ $engine == native ]]; then native=$result; fi
        if [[ ! $result =~ ^family=[0-9]+,flagged=[0-9]+,precedence=[0-9]+$ || $result != "$native" ]]; then
            printf 'HTTP rejection %s: invalid or differing observation: %s\n' "$engine" "$result" >&2
            return 1
        fi
    done
    printf 'native+interpreter\tsecond-field=flagged:long-name=flagged\tunproved=1,%s\n' "$native"
}

case "$method" in
    total-on-untrusted-input) total_on_untrusted_input ;;
    write-frame) write_frame ;;
    http-rejection) http_rejection ;;
    *) printf 'beyond-census: unknown measurement %s\n' "$method" >&2; exit 2 ;;
esac
