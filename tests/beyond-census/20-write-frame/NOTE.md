# Write frame for a mutable receiver

The census checks that [`http_server::Connection::clamp_deadline`](../../../library/http_server.lkj)
and the selected forwarding chain may write only `Connection.expires` through
the receiver. The probe appends two forwarding functions and `frame_probe` to
a staged copy of the production module. It exercises the absent-drain, clamp
and already-earlier deadline cases.

[`verify.lkj`](verify.lkj) rechecks the emitted lkjscript IR with the compiler
checker. It resolves `expires` to the field of the nominal `Connection` type,
selects the actual numeric callee at each call, and binds the first input leaf
to the receiver reborrow or the probe's local `Connection`. An empty frame
refuses the direct call, establishing that the production method writes
`expires`. The allowed frame admits all five selected calls in the lawful
probe. In the twin the innermost helper writes and restores `phase`. The
checked summary carries that write through the outer helper and reports
`E_OBLIGATION` at the first call in `frame_probe`.

Both execution routes use the frame check before entering the specimen. The
interpreter runs the admitted IR and the native route executes a static Linux
x86-64 image built from those IR bytes with optimization disabled. The twin
fails before either route executes it. A separate execution control admits
the twin with the ordinary checker and observes the same deadline and phase.
`frame_probe` uses a directory grant for the fixture's file and a stdout grant
for the assertion result. The loans are local to their selected calls and
the open file is owned by the probe's connection.

Run `tools/real-programs/beyond-census.sh --check 20-write-frame`. To retain the
numeric sites, located refusals, IR and native image hashes, run
`bash tools/real-programs/census-gaps.sh write-frame COMPILER REPO REPO/tests/beyond-census/20-write-frame WORK`
with absolute paths. The expected row has one refused twin and zero residuals.
