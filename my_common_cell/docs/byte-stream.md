# Byte stream building blocks

Byte zero occupies the least significant eight bits. All lengths count bytes.
Choose the component according to where the stream state lives.

| Operation | Component | State |
| --- | --- | --- |
| Describe a word, select a run or expand its enables | [ByteWord](../src/logics/stream/byte_word.veryl) | None |
| Bound a span by word count and a region boundary | `ByteSpan` | None |
| Find the valid lanes and dense byte offset of a beat | `ByteLanes` | None |
| Place a beat into a row or extract a window from a row | `ByteWindow` | None |
| Repack contiguous fragments starting at arbitrary lanes | [ByteRealigner](../src/modules/stream/byte_realigner.veryl) | One accumulator and an optional input slice |
| Convert a stream with both offsets fixed at zero | [StreamWidthConverter](../src/modules/stream/width_converter.veryl) | The same accumulator and slice |
| Read RAM into a dense packet | [RamToStream](../src/modules/memory/ram_to_stream.veryl) | Address, outstanding response and realigner |
| Write a dense packet into RAM | [StreamToRam](../src/modules/memory/stream_to_ram.veryl) | Address, packet state and realigner |

The RAM adapters require a positive power of two for `RAM_BYTES`, including
one. Their word address width must equal `ADDR_WIDTH` and the port must
carry exactly `8 * RAM_BYTES` data bits. These restrictions come from
splitting a byte address into a word and a lane. A dense stream can still
use any positive number of bytes per beat.

## Bytes and lanes

`ByteWord::<N>` describes one N-byte word. `Lane` selects a position in
0 through N−1. `Count` can also represent N. For a five-byte word,
`mask(1, 3)` returns `01110`. `expand` turns each mask bit into eight bit
enables. `take(word, 1, 3)` returns bytes 1, 2 and 3 in lanes 0 through 2.
It shifts the data and forms the low-byte mask in parallel. If a beat already
has enables, `unpack(word, lane, enables)` zeros the disabled bytes before
shifting. Holes remain holes.

Use a positive count on every stream beat. Partial input beats are legal
anywhere. Data, count, last and any relevant offsets stay stable while
stalled. For aligned streams, connect `data`, `count`, `last`, `valid` and
`ready` directly between modules. Place a width converter at a boundary
only if the two endpoints need different stream widths.

## A packet on a single stream

Use `ByteRealigner::<IN_BYTES, OUT_BYTES>` for one ordered packet stream.
Each side transfers on its own edge with valid and ready high. The source
keeps an unaccepted offer stable. Only the first accepted beat supplies
`dest_lane`. Each offer selects a nonempty contiguous run within the input
word. On output, consume the `m_count` bytes selected by `m_keep` in
ascending lane order. A mask-only consumer may leave `m_count` open. The last accepted output ends the packet. Reset drops the whole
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

Output stalls preserve data, mask, count and last. The draining edge at 4
may also accept the next packet. The trace uses the default Bypass mode.

### Register cuts

The accumulator has room for up to OUT_BYTES−1 retained positions and one
whole input beat. The first insertion may include unused destination lanes.
A pop shifts out one output word. A simultaneous push appends after the
remaining bytes. The accumulator never mixes two packets.

`MODE` selects a [ReadyValidSlice](ready-valid-slice.md) between the input
lane shift and the accumulator. The cut delays the normalized bytes and
their metadata together. A nonempty slice can already hold the next packet.

| Mode | Additional input beats stored | Cuts the ready path | Minimum cycles to a full or final output |
| --- | ---: | --- | ---: |
| Bypass | 0 | No | 1 |
| Forward | 1 | No | 2 |
| Reverse | 1 | Yes | 1 |
| Full | 2 | Yes | 2 |

Latency counts edges after the input handshake that supplies the required
bytes, with no existing backlog or stalls. A short interior fragment waits
for additional input. None of these modes waits for a whole packet before
producing output. See the [examples](../examples/) for measured cycles.

## Synchronous RAM endpoints

`RAM_BYTES` is a positive power of two. `ADDR_WIDTH` counts word address
bits. Both requests use byte addresses, so a four-byte port with eight
word address bits takes a ten-bit request address. Match the RAM port
width and address width to the attached memory. The caller guarantees
in-range access, any required exclusions and a common clock.

- `RamToStream::<RAM_BYTES, STREAM_BYTES>` accepts a start address and a
  positive byte length together. It reads every touched word once, including
  complete first and last words. Use ordinary memory where reading the other
  lanes has no side effects. A pending response blocks further reads until
  the packer can take it. On the first stalled edge the response moves into
  a holding register. A new read may issue on the edge that consumes the
  previous response. The request port reopens after the last output transfer.
- `StreamToRam::<STREAM_BYTES, RAM_BYTES>` accepts the destination address.
  Starting on the next cycle it accepts a dense packet. The final input
  closes admission while the packer drains any remaining words. Each write
  updates only selected bits. `done` is high on the final write edge. A new
  address can transfer from the following cycle.

Keep requests inactive during reset. Reset cancels held data and any
unissued work. Committed writes remain in memory. The stream reader and
writer share neither a memory array nor a controller. The
[copy example](../examples/src/ram_copy.veryl) wires them together.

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
