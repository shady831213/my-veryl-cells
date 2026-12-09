# Choosing a row

[BoundedIndex and IndexMath](../src/selection/index.veryl) supply the mask/index
conversions and cursor arithmetic. [RoundRobin](../src/selection/round_robin.veryl)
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

The integrating owner defines its own irreversible grant point and held-offer
state. The library does not prescribe a transaction table or bus scheduler.

The selector uses parallel prefix masks to isolate the first eligible bit,
with cyclic search controlled by the caller's cursor. Function
reuse is source reuse, not physical arbitration/storage sharing. Timing and area
depend on the caller's geometry, fanout and mapped implementation.

## Insertion Age

Use [AgeOrder and AgeSelect](../src/selection/age_order.veryl) when the owner
already tracks which rows are live. Several selectors can query one stored
ordering, for example to find the oldest eligible row and newest matching
row in the same cycle. The [timestamp-based oracle](../tests/src/selection/age_order.veryl)
checks all 256 subsets of eight rows after reset and under reused indices.
AgeSelect inspects the matrix in parallel. Replacing it with a single-port
RAM would change that interface's combinational latency and port bandwidth.
RoundRobin holds no row data. A ready/valid slice or mailbox holds only its
bounded transfer payload. Deep FIFO storage and keyed successor links are
the cells with independently addressable words suitable for a RAM provider.

## Keyed slot pool

Use [KeyedSlotPool](../src/allocation/keyed_slot_pool.veryl) when allocation
and per-key retirement must share ownership of the same rows. Keep payload
storage outside the cell. Drive the two ports independently, using their
values immediately before each rising edge.

| Port | Inspect | Commit at the rising edge | If blocked |
| --- | --- | --- | --- |
| Issue | Offer a key with `issue_valid`. | When `issue_valid && issue_ready`, capture `allocation` and reserve or write the payload row. | Hold valid and key until accepted. The pool supplies backpressure directly through `issue_ready`. |
| Lookup/retire | Drive `lookup_key`; `found` qualifies the payload row `oldest`. | Assert `retire` after the consumer accepts the payload or no longer needs the row. | On a miss, drive `retire=0`. On a stalled hit, leave the head in the pool. |

A lookup can inspect the head any number of times. Only a retire releases it.
If the pool is full and a retirement commits, capacity returns **after** the
edge. The issue and lookup keys may differ. An issue and a retirement can
commit together when both were eligible
before the edge. Reset drops all row ownership; coordinate external payload
users before reusing their rows.

The default [SparseSlotOrder](../src/allocation/sparse_order.veryl) searches
per-row head and tail flags. For many rows and a small key space, select
[RamSlotOrder](../src/allocation/ram_order.veryl) with an implementation of
[Ram1R1WContract](../src/memory/contract/ram_1r1w.veryl):

```veryl
alias module Directory = my_common_cell::RamSlotOrder::<my_generic_tech_cell::Ram1R1W>;
inst pool: my_common_cell::KeyedSlotPool::<Directory> #( DEPTH: 256, KEY_BITS: 4 ) (
    clk, rst_n, issue_valid, issue_key, issue_ready, allocation, lookup_key, found, oldest, retire,
);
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
