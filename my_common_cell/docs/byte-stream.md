# Byte stream building blocks

Byte zero occupies the least significant eight bits. All lengths count bytes.
Choose the component according to where the stream state lives.

| Operation | Component | State |
| --- | --- | --- |
| Bound a span by word count and a region boundary | `ByteSpan` | None |
| Find the valid lanes and dense byte offset of a beat | `ByteLanes` | None |
| Place a beat into a row or extract a window from a row | `ByteWindow` | None |
| Repack a packet across widths, with ready/valid on both sides | `ByteRealigner` | One shift register and packet metadata |

## A packet on a single stream

Use `ByteRealigner::<IN_BYTES, OUT_BYTES>` for one ordered packet stream.
Each side transfers on its own edge with valid and ready high. The source
keeps an unaccepted offer stable. Only the first accepted beat supplies
`dest_lane`. Each offer selects a nonempty contiguous run within the input
word. On output, consume just the lanes selected by `m_keep`, in ascending
order. The last accepted output ends the packet. Reset drops the whole
buffer, including any unaccepted output.

For four input and four output lanes, a packet with bytes A through E begins
at output lane two. A dot denotes a lane to ignore. Lanes run left to right
from zero. The table shows the values immediately before each rising edge.

| Edge | Input bytes | s_last | s_ready | Output bytes | m_keep [3:0] | m_last | m_ready |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | .ABC | 0 | 1 | idle | — | — | 1 |
| 2 | DE.. | 1 | 0 | ..AB | 1100 | 0 | 0 |
| 3 | DE.. | 1 | 1 | ..AB | 1100 | 0 | 1 |
| 4 | idle | — | 1 | CDE. | 0111 | 1 | 1 |

Output stalls preserve data, mask and last. The draining edge at 4 may also
accept the next packet. The upstream ready path includes downstream ready.
A `ReadyValidSlice` can cut that path where the surrounding design requires it.

## Interleaved streams or retained rows

When each transaction already has storage, keep its own identity, length and
beat counter. For an eight-byte word, eight beats and a 4096-byte region,
`ByteSpan::<8, 8, 4096>::capacity` at byte 1 is 63. At byte 4093 it is 3.
For each span, clip the caller's remaining length by the capacity of every
endpoint. For an exact read, call `prefix` with the source lane and this
positive limit. The result supplies the transfer size as a base-two exponent
and the actual byte count. Repeat for any tail. A masked destination can
choose its own word size.

At source lane 1 and limit 19, the first span reads seven then eight bytes.
`ByteLanes::<8>::locate` returns dense offsets 0 and 7. Use `unpack_bytes`
before `ByteWindow::place` and merge disjoint parts into an initially empty
row. To emit at destination lane 3, extract at offsets 0, 5 and 13, shift to
the selected lane and intersect the last mask with `through(2)`. The three
beats carry five, eight and two bytes. The remaining four bytes form a new
span. No state is shared between transactions.

## Backpressure and capacity

`GrantHold` preserves a one-hot choice whenever a visible offer stalls.
The selected source still holds the payload. Assert stall for each cycle
with a valid offer and no acceptance. A new selection may appear after the
accepting edge.

`Occupancy` takes push and pop events that already passed admission.
For a capacity of four at level four, a simultaneous accepted pop and push
leaves the level at four. If storage cannot reuse a row on that edge,
admit only the pop and wait for level three before issuing another push.
The caller owns that scheduling decision. Clear wins over push and pop.
