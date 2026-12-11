#!/bin/sh
set -eu
printf 'resource sample %s\n' "$1"
printf 'available CPUs: '
nproc
grep -E '^(MemTotal|MemAvailable):' /proc/meminfo
for file in cpu.max cpu.stat memory.max memory.peak memory.events; do
    if [ -r "/sys/fs/cgroup/$file" ]; then
        printf 'cgroup %s:\n' "$file"
        cat "/sys/fs/cgroup/$file"
    fi
done
df -Pk .
if [ -d target ]; then du -sk target; fi
