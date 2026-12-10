# Total on untrusted input

For any input byte slice, [`ir_binary::read`](../../../src/ir_binary.lkj) must
return an `Option`, and [`http_protocol::parse_with_methods`](../../../library/http_protocol.lkj)
must return a `Result` for any supplied methods string. Allocation and stack
exhaustion are excluded.

The census stages the production decoder and its IR types with a two-module
root. It selects `ir_binary::read` and independently selects `parse_with_methods`
on the production parser file. For each entry it counts `site` rows marked
`residual` in the [ordinary report](../../../docs/ir.md#residual-instruction-report).
Counts include the selected checked call and owned-cleanup closure and may
include several instruction/class pairs on one source line.

| Entry | Explicit | Arithmetic | Division | Shift | Index | Range | Total |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `ir_binary::read` | 0 | 12 | 1 | 2 | 3 | 2 | 20 |
| `http_protocol::parse_with_methods` | 0 | 42 | 1 | 0 | 31 | 18 | 92 |

Exact Boolean-edge replay discharges the decoder fallback instructions.
Decoder operation names use a checked borrowed UTF-8 view. The HTTP parser
returns status 400 when request text fails UTF-8 validation.

Strict checked guards against an exact immutable slice length discharge three
decoder indices and ten parser indices. The proof tracks the scalar slot
occupant and applies at the numeric instruction that indexes the slice.
The same relation proves that adding one to that index stays representable.
This discharges three decoder additions and eight parser additions.
The shared half-open range proof checks both endpoints against the exact
extent and discharges one parser range. A strict bound below another current
`usize` discharges seventeen decoder increments and one parser increment.
`Reader::byte` checks its local cursor against a copy of its input descriptor.
This discharges both its byte index and its one-step advance.

Discharge needs a checked zero-residual judgment for each actual entry and
closure. Start with place-keyed facts for `Reader::at <= Reader::data.len()`
and the checked byte, advance and slice operations they justify. Today the
residual report is an inventory and makes no checked totality claim.
