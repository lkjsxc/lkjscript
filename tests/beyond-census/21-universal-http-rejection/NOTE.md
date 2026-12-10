# Universal rejection of invalid header names

Every request whose header name contains a byte outside the token set gets 400
from [`http_protocol::parse_with_methods`](../../../library/http_protocol.lkj).
One universal obligation remains open.

The offline fixture independently specifies the token alphabet. It passes 93
complete single requests through the real parser on each engine. It varies one
visible ASCII byte in `Bad<byte>Name` as the first header and excludes colon,
which delimits the name. Two additional requests put the invalid byte in the
second header or in a name longer than eight bytes. Production returns 400 in
both. Offline counterfactual results model the two caller mutants: each agrees
with all 93 template results and is flagged by its separate witness.

The literal claim also has a production counterexample. An unsupported version
returns 505 before field parsing, even with an invalid name in the following
header line. Discharge requires an explicit status-precedence decision or a
reviewed premise for reaching header parsing, then place-keyed flow that
establishes rejection for every scanned name position on the actual parser
entry. The finite controls supply examples for that work.
