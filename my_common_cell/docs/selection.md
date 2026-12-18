# Choosing a row

[BoundedIndex and IndexMath](../src/logics/selection/index.veryl) supply the mask/index
conversions and cursor arithmetic. [RoundRobin](../src/logics/selection/round_robin.veryl)
chooses from the current eligibility mask. The caller stores the cursor and
holds a public offer until it is accepted. With no eligible rows, ignore the
index and keep the cursor.

For ENTRIES=4 and continuously eligible indices {0,2,3}:

```text
selection opportunity     0       1       2       3       4
cursor                    1       3       3       0       1
selected index            2       3       3       0       2
grant accepted            yes     no      yes     yes     yes
cursor after edge         3       3       0       1       3
```

The owner updates to `(accepted_index + 1) modulo ENTRIES` only on irrevocable
grant acceptance; no grant leaves the cursor unchanged. A held public offer
must also retain its owner until acceptance. The selector alone does not freeze
changing eligibility or guarantee progress. With the owner obeying these rules,
a continuously eligible requester waits at most ENTRIES-1 *other accepted grants*;
this is not a clock bound when the consumer stalls.

Use [GrantHold](../src/modules/selection/grant_hold.veryl) after the selector
when a visible offer can stall. Feed the one-hot choice into `choice`. Route
`selected` to the payload mux and to the cursor update. Assert `stall` on
each valid, unaccepted edge. The source keeps the payload stable. The module
remembers only the selected row until the transfer completes.

The selector uses parallel prefix masks to isolate the first eligible bit,
with cyclic search controlled by the caller's cursor. Function
reuse is source reuse, not physical arbitration/storage sharing. Timing and area
depend on the caller's geometry, fanout and mapped implementation.

## Insertion Age

Use [AgeOrder](../src/modules/selection/age_order.veryl) and
[AgeSelect](../src/logics/selection/age_select.veryl) when the owner
already tracks which rows are live. Several selectors can query one stored
ordering, for example to find the oldest eligible row and newest matching
row in the same cycle. The [timestamp-based oracle](../tests/src/modules/selection/age_order.veryl)
checks all 256 subsets of eight rows after reset and under reused indices.
AgeSelect inspects the matrix in parallel. Replacing it with a single-port
RAM would change that interface's combinational latency and port bandwidth.
RoundRobin holds no row data. A ready/valid slice or mailbox holds only its
bounded transfer payload. Deep FIFO storage and keyed successor links are
the cells with independently addressable words suitable for a RAM provider.

## Reserving and retiring rows

Pick the smallest owner that knows when a row can be reused.

| State already held by the caller | Cell | Capacity and order |
| --- | --- | --- |
| The state of each payload row | [OrderedSlotCursors](../src/modules/allocation/ordered_slot_cursors.veryl) | Supply `slot_ready` for `allocate_index`. Retire the head in order. With `REUSE_ON_RETIRE` a busy tail can be replaced when that exact row retires. |
| Payloads with a single issue order | [OrderedSlotPool](../src/modules/allocation/ordered_slot_pool.veryl) | Two cursors and an occupancy counter select the next free row and the oldest reserved row. |
| Payloads with independent issue orders | [KeyedSlotPool](../src/modules/allocation/keyed_slot_pool.veryl) | A free-row bitmap serves all keys. A directory identifies the oldest reserved row for each key. |

Both pools share the following handshake and use distinct port types.
The caller owns payload storage, completion and errors. A row can be reserved
several cycles before its data arrives. A younger payload completing first
cannot change the order of retirement within its FIFO.

| Operation | Before the rising edge | At the edge |
| --- | --- | --- |
| Reserve | Assert `issue_valid`. Hold a blocked offer and its issue sideband stable. | Sample `allocation` only on `issue_valid && issue_ready`. |
| Inspect | `found` indicates a reserved head. Use `oldest` to check its payload. | Leave `retire` low to retain the row. A miss reserves nothing. |
| Release | Assert `retire` only on a hit whose payload the caller can release. | The next head becomes visible after the edge. Capacity released from a full pool is available next cycle. |
| Clear | Quiesce external users first. Assert `clear` to suppress both handshakes. | All ownership and ordering state becomes empty, including pending directory reads. Payload memory stays with the caller. |

The ports operate independently. A new issue cannot satisfy a lookup on the
same edge. One allocation and one retirement can commit together given a free
row and an existing head. Example with a full two-row FIFO and its third
offer held during backpressure, sampled just before each edge.

```text
edge                1    2    3    4    5    6
issue_valid         1    1    1    1    0    0
issue_ready         1    1    0    1    1    1
accepted row        A    B    -    A    -    -
found               0    1    1    1    1    0
oldest              -    A    A    B    A    -
retire              0    0    1    1    1    0
```

### Selecting a port

[SlotPort](../src/interfaces/allocation/slot_port.veryl) carries the six
common signals. `SlotPortWith::<ISSUE, LOOKUP>` adds two typed inputs.
`ISSUE` describes the offered reservation. `LOOKUP` describes the query.
The query may change while the issue port stalls. Both ports
provide `pool` and `client` modports. Use at least one row bit even at depth one.

The [reorder buffer example](../examples/README.md#reorder-buffer) shows
how a client uses the reserved row numbers to accept out-of-order results.

```veryl
inst fifo: my_common_cell::SlotPort #( INDEX_BITS: 2 );
inst rows: my_common_cell::OrderedSlotPool #( DEPTH: 3 ) (
    clk, rst_n, clear, slots: fifo,
);
```

For a custom policy, declare the concrete modport on the module.
The [masked head test](../tests/src/modules/allocation/slot_pool.veryl)
uses `SlotPortWith::<SlotTestData::Request, SlotTestData::ClassMask>::pool`.
It stores a two-bit class from a request record. A four-bit mask selects
which classes the consumer accepts. The inner FIFO still determines the head.

### Keyed slot pool

Use `issue_sideband` as the key to append and `lookup_sideband` as the key
to inspect or retire. Supply the same packed key type for both sidebands.
Their values may differ. Each key has its own FIFO order. The pool derives
the key width and passes it to the selected [order module](../src/modules/allocation/order.veryl).
The default [SparseSlotOrder](../src/modules/allocation/sparse_order.veryl)
searches per-row head and tail flags. For many rows and a small key space,
select [RamSlotOrder](../src/modules/allocation/ram_order.veryl) with a
[1R1W provider](../src/modules/memory/contract/ram_1r1w.veryl).

```veryl
alias module Directory = my_common_cell::RamSlotOrder::<my_generic_tech_cell::Ram1R1W>;
// QueueTypes::Key is a four-bit type declared in the caller's package.
inst slots: my_common_cell::SlotPortWith::<QueueTypes::Key, QueueTypes::Key> #( INDEX_BITS: 8 );
inst pool: my_common_cell::KeyedSlotPool::<QueueTypes::Key, Directory> #( DEPTH: 256 ) (
    clk, rst_n, clear, slots,
);
assign slots.issue_valid = offer;
assign slots.issue_sideband = request_key;
assign slots.lookup_sideband = response_key;
assign slots.retire = slots.found && consumed;
```

Both policies use the pool's single free-row bitmap and allocator.

For example, 256 slots with 16 keys need a 256 × 8 link RAM and a
16-entry directory. Each edge can append to a tail and read a retiring
head's successor. When both ports are active the addresses are distinct:
the retiring head has a successor, so it cannot be any queue's tail.
The RAM result supplies the new head in the following cycle, including
for a second retire of the same key. The integrator must time the path
from the RAM output through head selection back to the RAM address.

The register implementation scales with live-row capacity even for wide,
sparse keys. The RAM implementation pays for every possible key encoding
and retains a free-row search across the pool. Compare both at the actual
row count, key width and memory macro before choosing by area or frequency.
