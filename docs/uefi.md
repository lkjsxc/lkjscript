# x86-64 UEFI scalar route

`velvalia check --target x86_64-uefi SOURCE` checks the ordinary program and
admits the selected scalar entry. `velvalia build` with the same target writes
a PE32+ EFI application. Both commands accept source or checked IR and select
`main`, then `probe`, unless given `--entry NAME`. The default image path adds
`.efi` to the input path.

The entry is `fn() -> u8`. Reachable functions may use unit, Boolean, character,
floating-point and at most 64-bit integer locals and results. The admitted
operations cover scalar computation, control flow and direct calls. Admission
rejects host grants, indirect calls, storage requiring allocation and other
effects. Target builds use the original independently checked IR.

The image uses the compiler's x86-64 instruction selector and PC-relative
relocations. The UEFI entry uses the X64 firmware loader ABI, disables maskable
interrupts and switches to a 64 KiB image-resident stack. The existing function
prologues enforce its floor. The shim records the numeric trap code, source file
index and line in a private zero-initialized page. Firmware still owns services
and the active page tables during this probe. The image assumes ring 0 and the
QEMU debug-exit device at port `0xf4`.

Image results 0–125 write that byte to debug-exit. Stack exhaustion writes 127.
Other traps and results outside 0–125 write 126. QEMU reports `2 * value + 1` as
its process status. The writer emits three sections for code, zero-filled stack
and trap storage, and base relocation padding.

Run the source, IR and firmware checks with
`sh tools/uefi-s1-test.sh target/velvalia`. The test defaults to TCG
`pc-q35-8.2` and OVMF 4 MiB firmware. Set `QEMU_SYSTEM_X86_64`, `OVMF_CODE`
and `OVMF_VARS` to select the installed tools and firmware. QEMU modifies a
private copy of the variables image for each boot.
