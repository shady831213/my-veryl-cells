# Common hardware cells

This native Veryl library provides reusable transport, storage and selection
components. Interfaces depend on payload types, dimensions and clock/reset
contracts, not on a particular device protocol or software lifecycle.

## Finding a cell

Edit API contracts and WaveDrom examples beside their declarations in `src/`.
Run `veryl doc` from this directory to generate the HTML reference at
`doc/index.html`. Handwritten [integration guides](docs/) show how
to choose and connect cells. The directory names below describe ownership;
Veryl symbols use the `my_common_cell` namespace.

| Source | Cells and purpose |
| --- | --- |
| [allocation](src/allocation) | Occupancy counts accepted obligations. KeyedSlotPool owns row allocation. Its ordering policy uses sparse row metadata or a dense key directory with synchronous link RAM. |
| [selection](src/selection) | BoundedIndex and IndexMath handle encoding and cursor arithmetic. RoundRobin selects a grant. AgeOrder and AgeSelect track and query insertion order. |
| [stream](src/stream) | ReadyValidSlice cuts handshake paths. GrantHold retains a selection under backpressure. [Byte streams](docs/byte-stream.md) covers ByteSpan, ByteLanes, ByteWindow and ByteRealigner. |
| [cdc](src/cdc) | DuplexMailbox passes one message per direction. AsyncQueue buffers one-way traffic in registers. RamAsyncQueue uses the same Gray-pointer FIFO with an independent-clock RAM provider. |
| [memory](src/memory) | Synchronous RAM wrappers, their [ports](src/memory/port) and [provider contracts](src/memory/contract). Technology providers live under [my_generic_tech_cell](../my_generic_tech_cell). |
| [bus/register](src/bus/register) | AxiLiteRegisterFrontend bridges AXI4-Lite to RegisterPort. |

Integration examples cover [stalled transfers in all four slice modes](docs/ready-valid-slice.md),
[selecting and retaining a grant](docs/selection.md) and
[connecting a register target](docs/bus.md). [Source provenance](../PROVENANCE.md)
records the imported implementations. The keyed slot pool derives from
[PDMA's per-ID row tracker](https://github.com/shady831213/pdma/blob/e1ae50b3e24655d79c7b4b2f58a56958e39b488a/rtl/src/dma/memory/axi/outstanding.veryl).

## Integrating the CDC cells

The package entry [constraints/ip.tcl](constraints/ip.tcl) loads the cell
constraints and exports validation, native path descriptions and synchronizer
queries. [constraints/cdc/objects.tcl](constraints/cdc/objects.tcl) resolves shared
physical objects. The integrator supplies platform clocks, delay budgets,
reset coordination and physical skew/MTBF qualification.

Bind the payload-typed mailbox and async queue checkers from
[verification/cdc](verification/cdc) to their actual
instances. They observe data, order, capacity and backpressure. The integrating
scenario supplies liveness and end-of-test drain checks. The corresponding
ready/valid checker lives in [verification/stream](verification/stream).
Source, native tests, constraints and passive checkers use the same functional
directory names. A directory is present only when its cell has such a resource.

For a RAM-backed FIFO, bind `RamAsyncQueue::<YourRam1R1WAsync>` and identify
the constraint binding as `cell RamAsyncQueue`. The pointer chains and transfer
contract match AsyncQueue. The provider owns read/write clocks, macro timing
arcs and the same-address collision aperture. Qualify that macro at integration;
the register-array payload constraint applies only to the register implementation.
For direct SDC use, pass `RamAsyncQueue` as the final argument to `common_cell_cdc::async_queue`.
On consecutive reads the consumer sees each RAM return directly. When it stalls,
one destination word retains the head after the RAM output expires.


For direct timing integration, source `constraints/ip.tcl` and invoke
`common_cell_cdc::duplex_mailbox` or `common_cell_cdc::async_queue` with an instance
path, the actual source/destination clock collections and a maximum-delay budget
in the active SDC units. Loading the entry defines functions only. Apply/check
those constraints separately from structural CDC review; no waiver is inherited.
An integration that optimizes away hierarchy may call
`common_cell_cdc::set_source_names` with a resolver returning the native source
names of a current physical object. This supplements normal object-name lookup;
tool-specific queries stay with that adapter. Object collections must be freshly
resolved after synthesis, not saved across mapping.

Device-specific decoding, resource ownership, fault recovery and lifecycle policy
belong to consumers. Repeated application syntax alone does not justify adding a
component to this library.

## Verification

The FIFO uses the standard Gray converters and synchronizers. Both stores
share the pointer controller in this package. The library tests use the
[`upstream-7e5c4e61-generic-struct` recipe](https://github.com/shady831213/my-veryl/blob/3a83b697dac889ac752153f1a16ea00a71472500/UPSTREAM.md#compiler-candidate-7e5c4e61)
with the official standard library. From this package's `tests` directory:

```sh
VERYL_DUT_REUSE=0 veryl test
VERYL_DUT_REUSE=0 veryl test --backend cranelift
```

The imported tests cover slice modes, custody/pressure, selection, RAM masks,
depths, forwarding and clock ownership. The mailbox test checks independent wide
payload types, retained snapshots, backpressure and no duplicate delivery.
The startup test covers both release orders and early custody with a reset peer.
The Tcl check for both queue constraint bindings runs with
`tclsh tests/constraints/cdc/async_queue.tcl`. Consumers own integration
scenarios and bindings. Cell tests do not replace
system-level randomized verification, protocol VIP checks, CDC/RDC or physical qualification.
