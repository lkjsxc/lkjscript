# Total on untrusted input

For any input byte slice, [`ir_binary::read`](../../../src/ir_binary.vva) must
return an `Option`, and [`http_protocol::parse_with_methods`](../../../library/http_protocol.vva)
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
| `ir_binary::read` | 14 | 33 | 1 | 2 | 7 | 2 | 59 |
| `http_protocol::parse_with_methods` | 1 | 51 | 1 | 0 | 41 | 19 | 113 |

Discharge needs a checked zero-residual judgment for each actual entry and
closure. Start with place-keyed facts for `Reader::at <= Reader::data.len()`
and the checked byte, advance and slice operations they justify. Today the
residual report is an inventory and makes no checked totality claim.
