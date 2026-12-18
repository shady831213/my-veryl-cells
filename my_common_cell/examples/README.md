# Common cell examples

Run these from this directory. The native project uses the adjacent library
through its development override. It needs no technology provider.

```sh
veryl check
veryl build
VERYL_DUT_REUSE=0 veryl test
VERYL_DUT_REUSE=0 veryl test --backend cranelift
```

## Reorder buffer

[ReorderBuffer](src/reorder_buffer.veryl) places a tag, a result and a
completion bit in each row. [OrderedSlotPool](../src/modules/allocation/ordered_slot_pool.veryl)
owns the free space and the two cursors. A reserved head can still be
waiting for its result, so `rows.found` alone cannot authorize retirement.

1. On `issue_valid && issue_ready`, save the tag and send `issue_slot`
   with the work. Hold an unaccepted offer stable.
2. Return each ticket once, on a later edge, with `fill_valid`, `fill_slot`
   and `fill_data`. The reserved row guarantees space. The example has one
   fill port, so the producer must serialize simultaneous completions.
3. Consume the oldest tag and result on `retire_valid && retire_ready`.
   A stalled head retains its row. Other live rows can still receive results.

The [test](src/check_reorder_buffer.veryl) issues A, B and C into three rows.
D waits while the buffer is full. Each column shows the state just before
the edge. A fill becomes visible on the next cycle.

```text
edge                1  2  3  4  5  6  7  8  9 10 11 12
issue offered       A  B  C  D  D  D  D  D  D  D  -  -
issue accepted      A  B  C  -  -  -  -  -  -  D  -  -
fill                -  -  -  C  B  A  -  -  -  -  D  -
retire offered      -  -  -  -  -  -  A  A  A  B  C  D
retire accepted     -  -  -  -  -  -  -  -  A  B  C  D
```

D reuses A's row one edge after A retires. A result write and a retirement
can share an edge because they target different rows. The example uses
register arrays with a combinational head read and separate tag and result
writes. Reset and clear invalidate all rows without erasing the data.
Tickets carry no generation number. Stop or drain producers before clearing
the buffer so a late fill cannot overwrite a new reservation.

## One ordered stream

[stream.veryl](src/stream.veryl) drives four instances of
`ByteRealigner::<8, 8>`. The first word starts in lane 3 on both sides.
Thirty full words follow it. Two bytes close the packet. The sink stays
ready. The test checks the first output edge, every subsequent transfer,
the two boundary masks and the absence of extra output.

| Input cut | First output after acceptance | Consecutive output beats | Bytes | Relative mapped area |
| --- | ---: | ---: | ---: | ---: |
| Bypass | 1 cycle | 32 | 247 | 1.00 |
| Forward | 2 cycles | 32 | 247 | 1.44 |
| Reverse | 1 cycle | 32 | 247 | 1.40 |
| Full | 2 cycles | 32 | 247 | 1.64 |

The first three measurements are checked by simulation. The last column
comes from a separate comparison of the four standalone 64-bit realigners.
Each had dynamic lane offsets and count, all outputs exposed, identical
input and output budgets, no retiming and a 1 ns target. All four met the
setup target in that mapping. The ratios describe one pre-layout comparison.
The testbench and RAMs are outside that boundary. Recheck timing and area
with your widths, cell library and surrounding paths.

Start with Bypass. Forward separates the source shift from the insertion
shift. Reverse isolates upstream ready from downstream stalls. Full does
both. The accumulator still responds locally to output backpressure, so
an input cut alone cannot shorten every path from `m_ready`.

## Independent RAM ports

[RamCopy](src/ram_copy.veryl) connects an eight-byte read port and a four-byte
write port through a three-byte stream. This deliberately awkward ratio
exercises conversion and partial words. For bandwidth, choose a stream at
least as wide as the slower port can sustain.

```text
         one accepted (src, dst, length)
               |                 |
               v                 v
read RAM -> RamToStream ---> StreamToRam -> write RAM
                         <--- ready         data + bit mask
```

Drive a positive length and in-range byte addresses. Keep the request
stable until both endpoints can accept it. The reader owns the remaining
length. Its final beat carries the exact byte count and `last`. The writer
uses that boundary and the starting destination lane to form the final
mask. Observe `done` on the edge that commits the final write.

[The checker](src/check_ram_copy.veryl) runs 128 ranges including all
32 pairs of starting lanes and one full-memory transfer. It invalidates
idle read data and checks read addresses, every write byte and mask,
retirement and absence of extra accesses. Use independent memory ports.
The example supplies no arbitration or same-address collision policy.

See the [byte stream contracts](../docs/byte-stream.md) for buffering,
reset behavior and the differences between an ordered packet and retained
transaction rows.
