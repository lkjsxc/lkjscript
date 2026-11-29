#!/usr/bin/env bash
# Private, one-shot handoff between a seed-only bootstrap and its local consumer.
# Run from the repository root. This is not a persistent or cross-job cache.
set -euo pipefail
refuse() { printf 'FAIL bootstrap handoff: %s\n' "$*" >&2; exit 1; }

inputs() {
    local key=$1 unexpected link link_target
    [[ -f $key && ! -L $key ]] || refuse 'invalid store key'
    # Include the actual tree (including untracked files), not just Git's index.
    # The seed needs a plain source module for SHA. Share exactly the canonical
    # library file; every other alias still refuses. Bind this one link spelling
    # and the bytes actually read, without allowing an external input closure.
    [[ -d tools && ! -L tools ]] || refuse 'non-regular bootstrap input'
    local roots=(src library seed tools/bootstrap.sh tools/bootstrap-handoff.sh tools/store-key.sh)
    unexpected=$(find "${roots[@]}" ! -type d ! -type f ! -type l -print -quit) || refuse 'cannot enumerate bootstrap inputs'
    [[ -z $unexpected ]] || refuse 'non-regular bootstrap input'
    while IFS= read -r -d '' link; do
        IFS= read -r -d '' link_target < <(readlink -z -- "$link") || refuse 'non-regular bootstrap input'
        [[ $link == src/sha256.lkj && $link_target == ../library/sha256.lkj &&
           -d library && ! -L library && -f library/sha256.lkj && ! -L library/sha256.lkj ]] \
            || refuse 'non-regular bootstrap input'
    done < <(find "${roots[@]}" -type l -print0)
    {
        find "${roots[@]}" -print0 | LC_ALL=C sort -z &&
        find "${roots[@]}" \( -type f -o -type l \) -print0 | LC_ALL=C sort -z | xargs -0 -r sha256sum -z -- &&
        while IFS= read -r -d '' link; do
            printf 'alias=%s\0' "$link"
            readlink -z -- "$link"
        done < <(find "${roots[@]}" -type l -print0 | LC_ALL=C sort -z) &&
        printf 'store=%s\0key=%s\0' "$2" "$key" &&
        sha256sum -z -- "$key"
    } | sha256sum | cut -d' ' -f1
}

# Bind the receipt to a live ancestor, not merely a path left by an earlier run.
# /proc/stat field 22 is the process start tick, field 4 its parent.
proc_fields() {
    local record
    read -r record 2>/dev/null <"/proc/$1/stat" || return 1
    read -r -a fields <<<"${record##*) }"
    [[ ${#fields[@]} -ge 20 ]]
}
owner() {
    local boot_id
    local -a fields
    proc_fields "$1" || refuse 'bootstrap process unavailable'
    boot_id=$(cat /proc/sys/kernel/random/boot_id) || refuse 'cannot read boot identity'
    printf '%s %s %s\n' "$1" "${fields[19]}" "$boot_id"
}
live_owner() {
    local claim=$1 pid=$PPID boot_id
    local -a fields
    boot_id=$(cat /proc/sys/kernel/random/boot_id) || refuse "cannot read boot identity"
    while ((pid > 0)); do
        proc_fields "$pid" || break
        if [[ $claim == "$pid ${fields[19]} $boot_id" ]]; then
            return 0
        fi
        pid=${fields[1]}
    done
    refuse 'not a live same-run bootstrap ancestor'
}

case "${1:-}" in
    inputs)
        [[ $# == 3 ]] || refuse 'expected key and store'
        inputs "$2" "$3"
        ;;
    owner)
        [[ $# == 2 && $2 =~ ^[0-9]+$ ]] || refuse 'expected bootstrap process ID'
        owner "$2"
        ;;
    verify)
        [[ $# == 4 ]] || refuse 'expected private handoff, key and store'
        receipt=$2
        [[ $receipt =~ ^target/bootstrap\.[[:alnum:]]{6}/handoff$ &&
           -f $receipt && ! -L $receipt && ! -L ${receipt%/*} ]] || refuse 'missing private receipt'
        [[ -f target/lkjscript && ! -L target/lkjscript && -x target/lkjscript ]] || refuse 'missing or invalid compiler'
        claim=$(sed -n '2p' "$receipt") || refuse 'cannot read receipt'
        live_owner "$claim"
        actual_inputs=$(inputs "$3" "$4") || refuse 'cannot hash bootstrap inputs'
        actual_compiler=$(sha256sum target/lkjscript | cut -d' ' -f1) || refuse 'cannot hash compiler'
        if ! printf 'lkjscript-bootstrap-handoff-v2\n%s\n%s\n%s\n' "$claim" "$actual_inputs" "$actual_compiler" | cmp -s - "$receipt"; then
            refuse 'changed inputs or compiler identity'
        fi
        rm -- "$receipt" || refuse 'cannot consume receipt'
        printf 'ok bootstrap handoff (seed fixed point, compiler sha256=%s)\n' "$actual_compiler"
        ;;
    *) refuse 'expected inputs, owner or verify' ;;
esac
